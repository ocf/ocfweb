from typing import Any
from typing import Dict

from django import template

register = template.Library()

OCF_LATITUDE = 37.8693847
OCF_LONGITUDE = -122.259544


@register.inclusion_tag('partials/ocf-map.html')
def ocf_map(width: str, height: str) -> Dict[str, Any]:
    return {
        'width': width,
        'height': height,
        'ocf_latitude': OCF_LATITUDE,
        'ocf_longitude': OCF_LONGITUDE,
    }
