from django.contrib import admin
from .models import Order

@admin.register(Order)
class OrderAdmin(admin.ModelAdmin):
    # الحقول التي ستظهر في القائمة
    list_display = ('order_number', 'sender_name', 'receiver_name', 'total_amount', 'created_at')
    
    # حقول البحث
    search_fields = ('order_number', 'sender_name', 'sender_phone', 'receiver_phone')
    
    # الفلترة الجانبية
    list_filter = ('destination_city', 'created_at')