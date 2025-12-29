from django import forms
from .models import Order

# 1. نموذج تسجيل الطلب
class OrderForm(forms.ModelForm):
    class Meta:
        model = Order
        # نستبعد حقول الوقت والمستخدم لأن النظام سيعبئها
        exclude = ['created_at', 'updated_at', 'created_by']
        
        widgets = {
            'client_name': forms.TextInput(attrs={'class': 'form-control', 'placeholder': 'اسم العميل'}),
            'phone_number': forms.TextInput(attrs={'class': 'form-control', 'placeholder': 'رقم الهاتف'}),
            'governorate': forms.Select(attrs={'class': 'form-select'}),
            'address_details': forms.Textarea(attrs={'class': 'form-control', 'rows': 2}),
            'status': forms.Select(attrs={'class': 'form-select'}),
        }

# 2. نموذج البحث للتقارير (غير مرتبط بقاعدة البيانات مباشرة)
class ReportFilterForm(forms.Form):
    # نستورد خيارات المحافظات من المودل
    GOVERNORATE_CHOICES = [('', '--- كل المحافظات ---')] + Order.GOVERNORATE_CHOICES
    
    date_from = forms.DateField(
        required=False, 
        widget=forms.DateInput(attrs={'type': 'date', 'class': 'form-control'}), 
        label="من تاريخ"
    )
    date_to = forms.DateField(
        required=False, 
        widget=forms.DateInput(attrs={'type': 'date', 'class': 'form-control'}), 
        label="إلى تاريخ"
    )
    governorate = forms.ChoiceField(
        choices=GOVERNORATE_CHOICES, 
        required=False, 
        widget=forms.Select(attrs={'class': 'form-select'}),
        label="المحافظة"
    )
    id_from = forms.IntegerField(
        required=False, 
        widget=forms.NumberInput(attrs={'class': 'form-control'}),
        label="من رقم طلب"
    )
    id_to = forms.IntegerField(
        required=False, 
        widget=forms.NumberInput(attrs={'class': 'form-control'}),
        label="إلى رقم طلب"
    )