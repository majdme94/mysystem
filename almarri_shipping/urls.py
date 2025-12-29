from django.contrib import admin
from django.urls import path, include
from shipping import views
from django.conf import settings
from django.conf.urls.static import static

urlpatterns = [
    path('admin/', admin.site.urls),
    
    # 1. روابط الـ API يجب أن تكون في الأعلى تماماً
    path('api/orders/', include('shipping.urls')), 
    path('api/search-orders/', views.search_orders, name='search_orders'),
    path('api/get-order-details/', views.get_order_details, name='get_order_details'),
    path('api/login/', views.api_login, name='api_login'),
    
    # 2. روابط الويب العادية تكون في الأسفل
    path('', views.login_view, name='login'),
    path('logout/', views.logout_view, name='logout'),
    path('dashboard/', views.dashboard, name='dashboard'),
    path('orders/', include('shipping.urls')), 

] + static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)