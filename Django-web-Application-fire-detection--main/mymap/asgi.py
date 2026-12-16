import os

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'mymap.settings')

from channels.routing import ProtocolTypeRouter, URLRouter
from django.core.asgi import get_asgi_application
from django.urls import path

django_asgi_app = get_asgi_application()

from superviseur.consummer import MQTTConsumer

application = ProtocolTypeRouter({
    "http": django_asgi_app,
    "websocket": URLRouter([
        path("ws/mqtt/", MQTTConsumer.as_asgi()),
    ]),
})
