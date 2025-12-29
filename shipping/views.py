from django.shortcuts import render, redirect, get_object_or_404
from django.contrib.auth.decorators import login_required, user_passes_test
from django.contrib import messages
from django.contrib.auth import login, logout
from django.contrib.auth.forms import AuthenticationForm
from django.contrib.auth.models import User
from django.db.models import Sum, Q, Count
from django.http import JsonResponse
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt 
import random
from datetime import datetime

# استيرادات Django Rest Framework الضرورية
from rest_framework.response import Response
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes, authentication_classes
from rest_framework.permissions import AllowAny

from .models import Order, CITIES, AuditLog 
from .forms import OrderForm 
from .serializers import OrderSerializer

# --- 1. التحقق من الصلاحيات والأمان ونظام الفروع ---
def is_admin(user):
    return user.is_superuser

def get_filtered_orders(user, queryset):
    """تحسين إدارة الفروع: الموظف العادي يرى شحناته فقط، المدير والمراجع يرى الكل"""
    if user.is_superuser or user.is_staff:
        return queryset
    return queryset.filter(created_by=user)

# --- 2. تسجيل الدخول والخروج ---
def login_view(request):
    if request.user.is_authenticated: 
        return redirect('dashboard')
    if request.method == 'POST':
        form = AuthenticationForm(request, data=request.POST)
        if form.is_valid():
            login(request, form.get_user())
            return redirect('dashboard')
    else: 
        form = AuthenticationForm()
    return render(request, 'shipping/login.html', {'form': form})

def logout_view(request):
    logout(request)
    return redirect('login')

# --- 3. تسجيل وتعديل الطلبات (مع سجل الرقابة والطباعة) ---
@login_required(login_url='login')
def new_order(request):
    all_orders = get_filtered_orders(request.user, Order.objects.all()).order_by('-created_at')[:50]
    popular_cities = Order.objects.values('destination_city').annotate(count=Count('destination_city')).order_by('-count')[:5]
    top_cities = [item['destination_city'] for item in popular_cities]
    
    success_order_id = None 

    if request.method == 'POST':
        order_id = request.POST.get('order_id')
        if order_id and order_id.strip():
            instance = get_object_or_404(Order, id=order_id)
            form = OrderForm(request.POST, request.FILES, instance=instance)
            action_type = 'UPDATE'
        else:
            form = OrderForm(request.POST, request.FILES)
            action_type = 'CREATE'

        if form.is_valid():
            order = form.save(commit=False)
            if action_type == 'CREATE':
                order.created_by = request.user
            if not order.order_number:
                order.order_number = f"ALM-{random.randint(1000000, 9999999)}"
            
            status_input = request.POST.get('status')
            if status_input: order.status = status_input
            
            order.save()

            log_details = f"تم حفظ الشحنة بمبلغ {order.total_amount}"
            amount_collected = order.paid_amount if action_type == 'CREATE' else 0

            AuditLog.objects.create(
                order_number=order.order_number,
                action=action_type,
                user=request.user,
                details=log_details,
                amount_collected=amount_collected
            )

            success_order_id = order.id 
            messages.success(request, f"✅ تم حفظ الطلب رقم {order.order_number}")
            
            return render(request, 'shipping/new_order.html', {
                'form': OrderForm(), 
                'cities_list': CITIES, 
                'top_cities': top_cities, 
                'all_orders': get_filtered_orders(request.user, Order.objects.all()).order_by('-created_at')[:50],
                'success_order_id': success_order_id 
            })
    else:
        form = OrderForm()

    return render(request, 'shipping/new_order.html', {
        'form': form, 'cities_list': CITIES, 'top_cities': top_cities, 
        'all_orders': all_orders, 'success_order_id': success_order_id
    })

# --- 4. واجهة تسليم الطلبات ---
@login_required(login_url='login')
def deliver_order(request):
    orders_all = get_filtered_orders(request.user, Order.objects.exclude(status='DELIVERED')).order_by('-created_at')[:20]
    search_query = request.GET.get('q', '')
    orders_list = None
    order = None

    if search_query:
        orders_list = get_filtered_orders(request.user, Order.objects.filter(
            Q(order_number__icontains=search_query) | Q(sender_phone__icontains=search_query) | Q(receiver_phone__icontains=search_query)
        )).distinct()
        if orders_list.count() == 1:
            order = orders_list.first()
            orders_list = None

    select_id = request.GET.get('select_id')
    if select_id:
        order = get_object_or_404(Order, id=select_id)

    if request.method == 'POST':
        order_id = request.POST.get('order_id')
        current_order = get_object_or_404(Order, id=order_id)
        new_payment = request.POST.get('new_payment')
        amount_collected_now = 0
        if new_payment:
            try:
                amount_collected_now = float(new_payment)
                current_order.paid_amount += amount_collected_now
            except ValueError: pass

        current_order.status = 'DELIVERED'
        if 'receiver_id_image' in request.FILES:
            current_order.receiver_id_image = request.FILES['receiver_id_image']
        current_order.save()
        
        AuditLog.objects.create(
            order_number=current_order.order_number, 
            action='DELIVER', 
            user=request.user, 
            details=f"تم التسليم النهائي للمستلم. تم تحصيل: {amount_collected_now} ريال",
            amount_collected=amount_collected_now
        )
        
        messages.success(request, f"✅ تم تسليم الطلب {current_order.order_number} بنجاح")
        return redirect('deliver_order')

    return render(request, 'shipping/deliver_order.html', {
        'orders_all': orders_all, 'orders_list': orders_list, 'order': order, 'search_query': search_query,
    })

# --- 5. لوحة التحكم (Dashboard) ---
@login_required(login_url='login')
def dashboard(request):
    start_date = request.GET.get('start_date')
    end_date = request.GET.get('end_date')
    orders_query = get_filtered_orders(request.user, Order.objects.all())

    if start_date and end_date:
        try:
            orders_query = orders_query.filter(created_at__date__range=[start_date, end_date])
        except ValueError: pass

    total_paid = orders_query.aggregate(total=Sum('paid_amount'))['total'] or 0
    total_amount_sum = orders_query.aggregate(total=Sum('total_amount'))['total'] or 0
    total_remaining = total_amount_sum - total_paid
    total_orders_count = orders_query.count()
    
    orders = orders_query.order_by('-created_at')[:10]
    
    return render(request, 'shipping/dashboard.html', {
        'orders': orders, 'total_revenue': total_paid, 'total_remaining': total_remaining,
        'total_orders_count': total_orders_count, 'start_date': start_date, 'end_date': end_date
    })

# --- 6. التقارير والرقابة المالية ---
@login_required(login_url='login')
def reports_view(request):
    start_date = request.GET.get('start_date')
    end_date = request.GET.get('end_date')
    city = request.GET.get('city')
    orders = get_filtered_orders(request.user, Order.objects.all())

    if start_date and end_date:
        orders = orders.filter(created_at__date__range=[start_date, end_date])
    if city and city != "الكل":
        orders = orders.filter(destination_city=city)

    total_paid = orders.aggregate(Sum('paid_amount'))['paid_amount__sum'] or 0
    total_amount = orders.aggregate(Sum('total_amount'))['total_amount__sum'] or 0
    stats = {
        'total_count': orders.count(), 'total_paid': total_paid,
        'total_amount': total_amount, 'total_remaining': total_amount - total_paid,
    }
    return render(request, 'shipping/reports.html', {
        'orders': orders, 'stats': stats, 'cities_list': CITIES,
        'start_date': start_date, 'end_date': end_date, 'selected_city': city
    })

@login_required(login_url='login')
@user_passes_test(is_admin)
def employee_financial_report(request):
    start_date = request.GET.get('start_date')
    end_date = request.GET.get('end_date')
    selected_user_id = request.GET.get('user_id')
    logs = AuditLog.objects.filter(amount_collected__gt=0).order_by('-timestamp')
    if start_date and end_date:
        logs = logs.filter(timestamp__date__range=[start_date, end_date])
    if selected_user_id and selected_user_id != 'all':
        logs = logs.filter(user_id=selected_user_id)
    employee_stats = logs.values('user__username', 'user__id').annotate(total_collected=Sum('amount_collected')).order_by('-total_collected')
    total_period_collected = logs.aggregate(Sum('amount_collected'))['amount_collected__sum'] or 0
    users_list = User.objects.all()
    return render(request, 'shipping/employee_financial_report.html', {
        'logs': logs, 'employee_stats': employee_stats, 'users_list': users_list,
        'start_date': start_date, 'end_date': end_date, 'total_period_collected': total_period_collected
    })

# --- 7. إدارة المستخدمين ---
@login_required(login_url='login')
@user_passes_test(is_admin)
def manage_users(request):
    users = User.objects.all().order_by('-date_joined')
    if request.method == 'POST':
        user_id = request.POST.get('user_id')
        username = request.POST.get('username')
        email = request.POST.get('email')
        role = request.POST.get('role')
        if user_id:
            u = get_object_or_404(User, id=user_id)
            u.username, u.email = username, email
            if request.POST.get('password'): u.set_password(request.POST.get('password'))
        else:
            if User.objects.filter(username=username).exists():
                messages.error(request, "اسم المستخدم موجود مسبقاً")
                return redirect('manage_users')
            u = User.objects.create_user(username=username, email=email, password=request.POST.get('password'))
        u.is_superuser, u.is_staff = (True, True) if role == 'admin' else (False, role == 'auditor')
        u.save()
        messages.success(request, "تمت عملية إدارة المستخدم بنجاح")
        return redirect('manage_users')
    return render(request, 'shipping/manage_users.html', {'users_list': users})

@login_required(login_url='login')
@user_passes_test(is_admin)
def delete_user(request, user_id):
    if request.user.id != user_id:
        get_object_or_404(User, id=user_id).delete()
        messages.success(request, "تم حذف المستخدم بنجاح")
    return redirect('manage_users')

@login_required(login_url='login')
@user_passes_test(is_admin)
def audit_log_view(request):
    logs = AuditLog.objects.all().order_by('-timestamp')
    return render(request, 'shipping/audit_log.html', {'logs': logs})

# --- 8. وظائف الـ API الموحدة والمصححة (حل مشكلة الـ 302) ---

@csrf_exempt
@api_view(['GET'])
@authentication_classes([]) # تعطيل الجلسات لمنع تحويل الـ 302
@permission_classes([AllowAny]) # السماح بالوصول العام
def api_orders_list(request):
    """جلب قائمة الطلبات لتطبيق Flutter والويب بدون تحويل 302 نهائياً"""
    orders = Order.objects.all().order_by('-created_at')
    serializer = OrderSerializer(orders, many=True)
    return Response(serializer.data)

@csrf_exempt
@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_create_order(request):
    serializer = OrderSerializer(data=request.data)
    if serializer.is_valid():
        order = serializer.save(created_by=request.user if request.user.is_authenticated else None)
        if not order.order_number:
            order.order_number = f"ALM-{random.randint(1000000, 9999999)}"
            order.save()
        return Response(serializer.data, status=status.HTTP_201_CREATED)
    return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

@csrf_exempt
@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_login(request):
    username = request.data.get('username')
    password = request.data.get('password')
    from django.contrib.auth import authenticate
    user = authenticate(username=username, password=password)
    if user:
        return Response({
            'status': True,
            'message': 'Login Successful',
            'user_id': user.id,
            'username': user.username,
            'is_superuser': user.is_superuser
        }, status=status.HTTP_200_OK)
    return Response({'status': False, 'message': 'Invalid Credentials'}, status=status.HTTP_401_UNAUTHORIZED)

@csrf_exempt
@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_deliver_order(request):
    try:
        order_id = request.data.get('order_id')
        new_payment = request.data.get('new_payment')
        
        current_order = get_object_or_404(Order, id=order_id)
        amount_collected_now = 0
        if new_payment:
            try:
                amount_collected_now = float(new_payment)
                current_order.paid_amount += amount_collected_now
            except ValueError: pass

        current_order.status = 'DELIVERED'
        
        # Handle Image Upload
        if 'receiver_id_image' in request.FILES:
            current_order.receiver_id_image = request.FILES['receiver_id_image']
            
        current_order.save()
        
        # Create Audit Log
        AuditLog.objects.create(
            order_number=current_order.order_number, 
            action='DELIVER', 
            user=request.user if request.user.is_authenticated else None, # Might be None if using API without token, need to handle this. For now allow None or simple user. 
            details=f"تم التسليم (APP). تم تحصيل: {amount_collected_now} ريال",
            amount_collected=amount_collected_now
        )
        
        return Response({'status': True, 'message': 'Delivery Successful', 'new_status': 'DELIVERED'}, status=status.HTTP_200_OK)
    except Exception as e:
        return Response({'status': False, 'message': str(e)}, status=status.HTTP_400_BAD_REQUEST)

# --- 9. الدوال العامة والطباعة ---
@login_required(login_url='login')
def orders_list(request):
    orders = get_filtered_orders(request.user, Order.objects.all().order_by('-created_at'))
    return render(request, 'shipping/orders_list.html', {'orders': orders})

@login_required(login_url='login')
def delete_order(request, order_id):
    if request.user.is_superuser:
        order = get_object_or_404(Order, id=order_id)
        AuditLog.objects.create(order_number=order.order_number, action='DELETE', user=request.user, details=f"حذف سجل بمبلغ {order.total_amount}")
        order.delete()
        messages.success(request, "🗑️ تم حذف السجل بنجاح")
    return redirect('new_order')

@login_required(login_url='login')
def receipt_view(request, pk):
    order = get_object_or_404(Order, pk=pk)
    return render(request, 'shipping/receipt.html', {'order': order, 'remaining': order.total_amount - order.paid_amount})

def search_orders(request):
    q = request.GET.get('q', '').strip()
    orders = get_filtered_orders(request.user, Order.objects.filter(
        Q(order_number__icontains=q) | Q(sender_name__icontains=q) | Q(sender_phone__icontains=q) | Q(receiver_phone__icontains=q)
    ))[:15]
    results = [{'id': o.id, 'order_number': o.order_number, 'sender_name': o.sender_name, 'status_display': o.get_status_display()} for o in orders]
    return JsonResponse({'results': results})

def get_order_details(request):
    o = get_object_or_404(Order, id=request.GET.get('id'))
    return JsonResponse({
        'id': o.id, 'order_number': o.order_number, 'sender_name': o.sender_name, 'sender_phone': o.sender_phone,
        'receiver_name': o.receiver_name, 'receiver_phone': o.receiver_phone, 'destination_city': o.destination_city,
        'total_amount': str(o.total_amount), 'paid_amount': str(o.paid_amount), 'status': o.status,
        'source_branch': o.source_branch, 'packages_count': o.packages_count, 'content_description': o.content_description
    })

@csrf_exempt
@api_view(['GET'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_reports(request):
    start_date = request.GET.get('start_date')
    end_date = request.GET.get('end_date')
    city = request.GET.get('city')
    
    orders = Order.objects.all().order_by('-created_at') # Use standard all() to avoid user restrictions for now, or match logic

    if start_date and end_date:
        try:
            orders = orders.filter(created_at__date__range=[start_date, end_date])
        except ValueError: pass
        
    if city and city != "الكل" and city != "null":
        orders = orders.filter(destination_city=city)

    # Calculate Stats
    total_paid = orders.aggregate(Sum('paid_amount'))['paid_amount__sum'] or 0
    total_amount = orders.aggregate(Sum('total_amount'))['total_amount__sum'] or 0
    stats = {
        'total_count': orders.count(),
        'total_paid': total_paid,
        'total_amount': total_amount,
        'total_remaining': total_amount - total_paid,
    }
    
    serializer = OrderSerializer(orders, many=True)
    
    return Response({
        'stats': stats,
        'orders': serializer.data
    })

@csrf_exempt
@api_view(['GET'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_users_list(request):
    users = User.objects.all().order_by('-date_joined')
    data = [{'id': u.id, 'username': u.username, 'email': u.email, 'is_superuser': u.is_superuser, 'is_staff': u.is_staff} for u in users]
    return Response(data)


@csrf_exempt
@api_view(['GET'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_cities_list(request):
    """Return the list of available destination cities for the mobile app."""
    try:
        # Ensure CITIES is JSON-serializable (convert to list)
        return Response({'cities': list(CITIES)})
    except Exception as e:
        return Response({'error': str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@csrf_exempt
@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
def api_manage_user(request):
    user_id = request.data.get('user_id')
    username = request.data.get('username')
    email = request.data.get('email')
    password = request.data.get('password')
    role = request.data.get('role') # admin, auditor, employee

    if user_id:
        u = get_object_or_404(User, id=user_id)
        u.username = username
        u.email = email
        if password: 
            u.set_password(password)
    else:
        if User.objects.filter(username=username).exists():
             return Response({'status': False, 'message': 'Username already exists'}, status=status.HTTP_400_BAD_REQUEST)
        u = User.objects.create_user(username=username, email=email, password=password)

    u.is_superuser = (role == 'admin')
    u.is_staff = (role == 'admin' or role == 'auditor')
    u.save()
    
    return Response({'status': True, 'message': 'User saved successfully'})

@csrf_exempt
@api_view(['POST']) 
@authentication_classes([])
@permission_classes([AllowAny])
def api_delete_user(request):
    user_id = request.data.get('user_id')
    u = get_object_or_404(User, id=user_id)
    u.delete()
    return Response({'status': True, 'message': 'User deleted'})

def get_customer_name(request):
    phone = request.GET.get('phone')
    last_order = Order.objects.filter(Q(sender_phone=phone) | Q(receiver_phone=phone)).last()
    return JsonResponse({'name': last_order.sender_name if last_order else ''})