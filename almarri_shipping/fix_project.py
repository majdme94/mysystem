import os
import shutil

# تحديد المسارات بناءً على مكان الملف الحالي
base_dir = os.getcwd()
app_name = 'shipping'
app_dir = os.path.join(base_dir, app_name)
templates_dir = os.path.join(app_dir, 'templates', app_name)

# 1. نقل ملف forms.py من مجلد القوالب إلى مجلد التطبيق الرئيسي
wrong_forms_path = os.path.join(templates_dir, 'forms.py')
correct_forms_path = os.path.join(app_dir, 'forms.py')

if os.path.exists(wrong_forms_path):
    # إذا كان الملف موجوداً في الوجهة، نقوم بحذفه أولاً لتجنب الأخطاء
    if os.path.exists(correct_forms_path):
        os.remove(correct_forms_path)
    
    shutil.move(wrong_forms_path, correct_forms_path)
    print(f"✅ تم نقل forms.py بنجاح إلى: {correct_forms_path}")
else:
    if os.path.exists(correct_forms_path):
        print("ℹ️ ملف forms.py موجود بالفعل في المكان الصحيح.")
    else:
        print(f"⚠️ لم يتم العثور على forms.py في {wrong_forms_path}")

# 2. نقل ملف views.py (احتياطاً إذا كان في المكان الخطأ)
wrong_views_path = os.path.join(templates_dir, 'views.py')
correct_views_path = os.path.join(app_dir, 'views.py')

if os.path.exists(wrong_views_path):
    if os.path.exists(correct_views_path):
        os.remove(correct_views_path)
    shutil.move(wrong_views_path, correct_views_path)
    print(f"✅ تم نقل views.py بنجاح إلى: {correct_views_path}")

# 3. إنشاء ملف urls.py إذا كان مفقوداً
urls_path = os.path.join(app_dir, 'urls.py')
urls_content = """from django.urls import path
from . import views

urlpatterns = [
    path('new/', views.create_order, name='create_order'),
    path('reports/', views.order_reports, name='order_reports'),
]
"""

if not os.path.exists(urls_path):
    with open(urls_path, 'w', encoding='utf-8') as f:
        f.write(urls_content)
    print(f"✅ تم إنشاء ملف urls.py بنجاح في: {urls_path}")
else:
    print("ℹ️ ملف urls.py موجود مسبقاً.")

print("\n🚀 اكتملت عملية الإصلاح! يمكنك الآن تشغيل السيرفر.")