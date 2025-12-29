from django.urls import path
from . import views

urlpatterns = [
    # --- 1. مسارات الـ API (تتطابق مع طلب Flutter: /api/orders/...) ---
    
    # تصحيح: هذا المسار يجب أن يوجه لـ api_orders_list المزودة بـ @api_view لمنع خطأ 500
    path('all-orders/', views.api_orders_list, name='api_orders_list'), 
    
    # مسار إنشاء شحنة من التطبيق
    path('create/', views.api_create_order, name='api_create_order'),
    path('deliver/', views.api_deliver_order, name='api_deliver_order'),
    
    # مسارات الـ API المساعدة (تم توحيد المسميات لسهولة الربط)
    path('search-api/', views.search_orders, name='api_search_orders'),
    path('details-api/', views.get_order_details, name='api_get_order_details'),
    path('details-api/', views.get_order_details, name='api_get_order_details'),
    path('customer-api/', views.get_customer_name, name='api_get_customer_name'),
    path('reports-api/', views.api_reports, name='api_reports'),
    path('users-api/list/', views.api_users_list, name='api_users_list'),
    path('users-api/cities/', views.api_cities_list, name='api_cities_list'),
    path('users-api/manage/', views.api_manage_user, name='api_manage_user'),
    path('users-api/delete/', views.api_delete_user, name='api_delete_user'),

    # --- 2. المسارات الأساسية (واجهة الويب Django التقليدية) ---
    path('', views.login_view, name='login'),
    path('logout/', views.logout_view, name='logout'),
    path('dashboard/', views.dashboard, name='dashboard'),
    path('new/', views.new_order, name='new_order'),
    path('deliver/', views.deliver_order, name='deliver_order'),
    path('all-orders-web/', views.orders_list, name='orders_list'), # مسار الويب العادي
    path('receipt/<int:pk>/', views.receipt_view, name='receipt_view'),
    path('delete/<int:order_id>/', views.delete_order, name='delete_order'),
    
    # --- 3. شاشات الإدارة والتقارير (بدون حذف) ---
    path('reports/', views.reports_view, name='reports_view'),
    path('manage-users/', views.manage_users, name='manage_users'),
    path('manage-users/delete/<int:user_id>/', views.delete_user, name='delete_user'),
    path('audit-log/', views.audit_log_view, name='audit_log_view'),
]