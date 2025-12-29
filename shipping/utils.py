from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from shipping import views

urlpatterns = [
    # --- الإدارة والمصادقة ---
    path('admin/', admin.site.urls),
    
    # جعل الصفحة الرئيسية للموقع تفتح واجهة تسجيل الدخول مباشرة
    path('', views.login_view, name='login'), 
    
    path('login/', views.login_view, name='login_page'),
    path('logout/', views.logout_view, name='logout'),
    
    # --- الواجهات الرئيسية ---
    path('dashboard/', views.dashboard, name='dashboard'),
    path('orders/new/', views.new_order, name='new_order'),
    path('orders/list/', views.orders_list, name='orders_list'),
    path('orders/deliver/', views.deliver_order, name='deliver_order'),
    
    # --- الإجراءات (الطباعة والحذف) ---
    path('receipt/<int:pk>/', views.receipt_view, name='receipt_view'),
    path('orders/delete/<int:order_id>/', views.delete_order, name='delete_order'),
    
    # --- روابط الـ API (للبحث والبيانات التلقائية) ---
    path('api/search-orders/', views.search_orders, name='search_orders'),
    path('api/get-order-details/', views.get_order_details, name='get_order_details'),
    path('api/get-customer-name/', views.get_customer_name, name='get_customer_name'),
]

# دعم ملفات الميديا (مثل صور الهويات) في بيئة التطوير
if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)