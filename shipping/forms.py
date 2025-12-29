from django import forms
from .models import Order, CITIES # استيراد القائمة من المودل
import re

class OrderForm(forms.ModelForm):
    # تحويل حقل المدينة إلى ChoiceField لاستخدام القائمة المحددة
    destination_city = forms.ChoiceField(
        choices=[('', 'اختر المدينة ---')] + [(city, city) for city in CITIES],
        widget=forms.Select(attrs={
            'class': 'form-input', 
            'id': 'destinationInput'
        }),
        label="الوجهة"
    )

    class Meta:
        model = Order
        # استبعاد الحقول التي يتم توليدها تلقائياً
        exclude = ['order_number', 'created_at', 'created_by', 'status', 'receiver_id_image']
        
        widgets = {
            'sender_name': forms.TextInput(attrs={'class': 'form-input', 'id': 'id_sender_name'}),
            'sender_phone': forms.TextInput(attrs={'class': 'form-input', 'id': 'id_sender_phone'}),
            'receiver_name': forms.TextInput(attrs={'class': 'form-input', 'id': 'id_receiver_name'}),
            'receiver_phone': forms.TextInput(attrs={'class': 'form-input', 'id': 'id_receiver_phone'}),
            'source_branch': forms.TextInput(attrs={'class': 'form-input', 'readonly': 'readonly'}), # جعل الفرع للقراءة فقط إذا أردت
            'total_amount': forms.NumberInput(attrs={'class': 'form-input', 'id': 'id_total_amount'}),
            'paid_amount': forms.NumberInput(attrs={'class': 'form-input', 'id': 'id_paid_amount'}),
            'content_description': forms.Textarea(attrs={'class': 'form-input', 'rows': 2, 'id': 'id_content_description'}),
            'notes': forms.Textarea(attrs={'class': 'form-input', 'rows': 2}),
            'packages_count': forms.NumberInput(attrs={'class': 'form-input'}),
        }

    # التحقق من صحة الاسم (ثنائي على الأقل)
    def clean_sender_name(self):
        val = self.cleaned_data.get('sender_name')
        if val and len(val.strip().split()) < 2:
            raise forms.ValidationError("يرجى إدخال الاسم ثنائياً على الأقل")
        return val

    # إضافة تحقق لرقم الهاتف (اختياري ولكن مفيد)
    def clean_sender_phone(self):
        phone = self.cleaned_data.get('sender_phone')
        if not phone.isdigit():
            raise forms.ValidationError("رقم الهاتف يجب أن يحتوي على أرقام فقط")
        return phone

class DeliveryForm(forms.ModelForm):
    # حقل إضافي لتسجيل دفعة مالية عند التسليم
    new_payment = forms.DecimalField(
        max_digits=10, 
        decimal_places=2, 
        initial=0,
        label="المبلغ المدفوع الآن",
        widget=forms.NumberInput(attrs={'class': 'form-input'})
    )
    
    class Meta:
        model = Order
        fields = ['receiver_id_image']
        widgets = {
            'receiver_id_image': forms.ClearableFileInput(attrs={'class': 'form-input'})
        }