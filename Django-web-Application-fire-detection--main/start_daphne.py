import os
import sys
from daphne.cli import CommandLineInterface

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'mymap.settings')

sys.argv = ["daphne", "-b", "0.0.0.0", "-p", os.environ.get('PORT', '8000'), "mymap.asgi:application"]
CommandLineInterface.entrypoint()
