from rest_framework import serializers
from .models import Order

class OrderSerializer(serializers.ModelSerializer):
    status_display = serializers.CharField(source='get_status_display', read_only=True)

    class Meta:
        model = Order
        fields = '__all__' # سيقوم بتحويل كل حقول الشحنة إلى JSON