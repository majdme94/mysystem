from django.db import models
from django.utils import timezone
from django.contrib.auth.models import User
from PIL import Image
from io import BytesIO
from django.core.files.base import ContentFile

CITIES = [
    'صنعاء', 'عدن', 
    'تعز - المدينة', 'تعز - الحوبان', 'تعز - التربة', 'تعز - الراهدة',
    'إب', 'ذمار', 'عمران',
    'الحديدة - المدينة', 'الحديدة - باجل', 'الحديدة - زبيد', 'الحديدة - بيت الفقية',
    'البيضاء', 'الضالع', 'لحج',
    'حضرموت - المكلا', 'حضرموت - سيئون', 'حضرموت - الشحر', 'حضرموت - تريم',
    'شبوة', 'صعدة', 'حجة', 'مأرب',
    'الجوف', 'أبين', 'المهرة', 'سقطرى', 'المحويت', 'ريمة'
]

STATUS_CHOICES = [
    ('RECEIVED', 'تم الاستلام'),
    ('DELIVERED', 'تم التسليم'),
    ('CANCELLED', 'تم الغاء الطلب'),
]

class Order(models.Model):
    order_number = models.CharField(max_length=20, unique=True, verbose_name="رقم البوليصة")
    created_at = models.DateTimeField(default=timezone.now, verbose_name="تاريخ الطلب")
    created_by = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, verbose_name="المستخدم")
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='RECEIVED', verbose_name="حالة الطلب")

    sender_name = models.CharField(max_length=100, verbose_name="اسم المرسل")
    sender_phone = models.CharField(max_length=20, verbose_name="هاتف المرسل")
    sender_id_image = models.ImageField(upload_to='ids/sender/', blank=True, null=True, verbose_name="هوية المرسل")

    receiver_name = models.CharField(max_length=100, verbose_name="اسم المستلم")
    receiver_phone = models.CharField(max_length=20, verbose_name="هاتف المستلم")
    receiver_id_image = models.ImageField(upload_to='ids/receiver/', blank=True, null=True, verbose_name="هوية المستلم")

    destination_city = models.CharField(max_length=50, verbose_name="الوجهة")
    source_branch = models.CharField(max_length=50, default="المركز الرئيسي", verbose_name="الفرع")
    content_description = models.TextField(verbose_name="المحتوى")
    packages_count = models.IntegerField(default=1, verbose_name="القطع")
    shipment_image = models.ImageField(upload_to='shipments/', blank=True, null=True, verbose_name="صورة البضاعة")

    total_amount = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    paid_amount = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    notes = models.TextField(blank=True, null=True, verbose_name="ملاحظات")

    def save(self, *args, **kwargs):
        if self.sender_id_image: self.compress_image(self.sender_id_image)
        if self.shipment_image: self.compress_image(self.shipment_image)
        super().save(*args, **kwargs)

    def compress_image(self, image_field):
        try:
            im = Image.open(image_field)
            if im.mode in ("RGBA", "P"): im = im.convert("RGB")
            im.thumbnail((800, 800))
            output = BytesIO()
            im.save(output, format='JPEG', quality=60)
            image_field.file = ContentFile(output.read(), name=image_field.name)
        except: pass

    @property
    def remaining_amount(self):
        return self.total_amount - self.paid_amount

# --- إضافة موديل سجل النشاط للرقابة ---
class AuditLog(models.Model):
    ACTION_CHOICES = [
        ('CREATE', 'إضافة شحنة'),
        ('UPDATE', 'تعديل مالي/بيانات'),
        ('DELETE', 'حذف سجل'),
        ('DELIVER', 'تسليم بوليصة'),
    ]
    order_number = models.CharField(max_length=50, verbose_name="رقم البوليصة")
    action = models.CharField(max_length=10, choices=ACTION_CHOICES, verbose_name="العملية")
    user = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, verbose_name="الموظف")
    amount_collected = models.DecimalField(max_digits=10, decimal_places=2, default=0, verbose_name="المبلغ المستلم")
    details = models.TextField(verbose_name="التفاصيل")
    timestamp = models.DateTimeField(auto_now_add=True, verbose_name="الوقت")

    class Meta:
        ordering = ['-timestamp']