from pathlib import Path
import os

# Build paths inside the project like this: BASE_DIR / 'subdir'.
BASE_DIR = Path(__file__).resolve().parent.parent

SECRET_KEY = 'django-insecure-change-me-please'
DEBUG = True

# إضافة الـ IP والـ localhost لضمان قبول الطلبات من كافة الأجهزة
ALLOWED_HOSTS = ['127.0.0.1', 'localhost', '192.168.23.165', '192.168.1.165', '0.0.0.0', '*']

# Application definition
INSTALLED_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    
    # تطبيقات المشروع الأصلية
    'shipping',
    
    # إضافات الربط الضرورية
    'rest_framework',        
    'corsheaders',            
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'corsheaders.middleware.CorsMiddleware', # يجب أن يكون في هذا الترتيب دائماً لمعالجة طلبات الويب
    'django.middleware.common.CommonMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'almarri_shipping.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'almarri_shipping.wsgi.application'

# Database - PostgreSQL الأصلي الخاص بك
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': 'shipping_db',
        'USER': 'postgres',
        'PASSWORD': 'admin', 
        'HOST': 'localhost',
        'PORT': '5432',
    }
}

# Internationalization
LANGUAGE_CODE = 'en-us'
TIME_ZONE = 'UTC'
USE_I18N = True
USE_TZ = True

# Static & Media files
STATIC_URL = 'static/'
STATICFILES_DIRS = [os.path.join(BASE_DIR, 'static')]
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'
MEDIA_URL = '/media/'
MEDIA_ROOT = os.path.join(BASE_DIR, 'media')

# ==========================================================
# إعدادات CORS الموحدة (السماح لكل المصادر لحل مشكلة الويب)
# ==========================================================

CORS_ALLOW_ALL_ORIGINS = True 
CORS_ALLOW_CREDENTIALS = True
CORS_ALLOW_METHODS = ["DELETE", "GET", "OPTIONS", "PATCH", "POST", "PUT"]
CORS_ALLOW_HEADERS = ["accept", "accept-encoding", "authorization", "content-type", "dnt", "origin", "user-agent", "x-csrftoken", "x-requested-with"]

# ==========================================================
# إعدادات REST Framework (تعريف نهائي شامل لمنع تحويل الـ 302)
# ==========================================================

REST_FRAMEWORK = {
    'DEFAULT_PERMISSION_CLASSES': [
        'rest_framework.permissions.AllowAny', # السماح بالوصول العام للـ API
    ],
    'DEFAULT_AUTHENTICATION_CLASSES': [
        # تم إزالة SessionAuthentication نهائياً لمنع تحويل الموبايل لصفحة اللوجن (302)
        'rest_framework.authentication.BasicAuthentication',
    ],
}

# النطاقات الموثوقة لمنع رفض طلبات واجهة الويب (تحديث المنفذ من صورتك الأخيرة)
CSRF_TRUSTED_ORIGINS = [
    'http://localhost:52484', # المنفذ الذي ظهر في صورتك الأخيرة
    'http://localhost:50943', 
    'http://127.0.0.1:8000', 
    'http://192.168.23.165',
    'http://192.168.1.165'
]