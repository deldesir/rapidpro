from django.conf.urls import include
from django.http import HttpResponsePermanentRedirect
from django.urls import re_path, reverse

from .views import ShortcutCRUDL, TeamCRUDL, TicketCRUDL, TopicCRUDL


def legacy_status_redirect(request, folder, uuid=None):
    """
    Redirects ticket URLs from before the status segment was dropped, e.g. /ticket/mine/open/<uuid>/
    """
    root = reverse("tickets.ticket_list")  # carries the script prefix when the app is served under a sub-path
    url = f"{root}{folder}/{uuid}/" if uuid else f"{root}{folder}/"
    if request.META.get("QUERY_STRING"):
        url += f"?{request.META['QUERY_STRING']}"
    return HttpResponsePermanentRedirect(url)


urlpatterns = [
    re_path(r"^ticket/(?P<folder>[a-z0-9\-]+)/(?:open|closed)/((?P<uuid>[a-z0-9\-]+)/)?$", legacy_status_redirect),
    re_path(r"^", include(ShortcutCRUDL().as_urlpatterns())),
    re_path(r"^", include(TeamCRUDL().as_urlpatterns())),
    re_path(r"^", include(TicketCRUDL().as_urlpatterns())),
    re_path(r"^", include(TopicCRUDL().as_urlpatterns())),
]
