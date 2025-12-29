import urllib.request
url='http://127.0.0.1:8000/api/orders/users-api/cities/'
try:
    with urllib.request.urlopen(url, timeout=5) as r:
        print(r.read().decode())
except Exception as e:
    print('ERROR:', e)
