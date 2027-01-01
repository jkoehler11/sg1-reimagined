"""Whom to believe on the internet, for the tools that fetch: import trust. Windows loads the authorities it knows only when one of its own programs first needs them, and Python sees
no more than what is loaded. So the list that comes with pip is given to it as well, and to every tool that is started from here."""
import os

if os.name == "nt" and "SSL_CERT_FILE" not in os.environ:
    try:
        from pip._vendor import certifi
        os.environ["SSL_CERT_FILE"] = certifi.where()
    except ImportError:
        pass
