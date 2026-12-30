const Map<int, String> defaultTemplateSyncIds = {
  1: '00000000-0000-4000-8000-000000000001',
  2: '00000000-0000-4000-8000-000000000002',
  3: '00000000-0000-4000-8000-000000000003',
  4: '00000000-0000-4000-8000-000000000004',
  5: '00000000-0000-4000-8000-000000000005',
};

const Map<String, String> defaultTemplateSyncIdsByName = {
  'Solid Background': '00000000-0000-4000-8000-000000000001',
  'Gradient Background': '00000000-0000-4000-8000-000000000002',
  'Gradient Bubble Overlay': '00000000-0000-4000-8000-000000000003',
  'Solid Bubble Overlay': '00000000-0000-4000-8000-000000000004',
  'Image Background': '00000000-0000-4000-8000-000000000005',
};

const String solidBackgroundTemplate = '''
{
  "type": "solid_background",
  "color": null,
  "next": {
    "type": "page_counter",
    "next": {
      "type": "padding",
      "horizontal": 40.0,
      "vertical": 50.0,
      "next": {
        "type": "text"
      }
    }
  }
}''';

const String gradientBackgroundTemplate = '''
{
  "type": "gradient_background",
  "gradient": null,
  "next": {
    "type": "page_counter",
    "next": {
      "type": "padding",
      "horizontal": 40.0,
      "vertical": 50.0,
      "next": {
        "type": "text"
      }
    }
  }
}''';

const String gradientBubbleOverlayTemplate = '''
{
  "type": "gradient_background",
  "gradient": null,
  "next": {
    "type": "bubble_overlay",
    "next": {
      "type": "page_counter",
      "next": {
        "type": "padding",
        "horizontal": 40.0,
        "vertical": 50.0,
        "next": {
          "type": "frosted_glass",
          "next": {
            "type": "padding",
            "horizontal": 16.0,
            "vertical": 16.0,
            "next": {
              "type": "text"
            }
          }
        }
      }
    }
  }
}''';

const String solidBubbleOverlayTemplate = '''
{
  "type": "solid_background",
  "color": null,
  "next": {
    "type": "bubble_overlay",
    "next": {
      "type": "page_counter",
      "next": {
        "type": "padding",
        "horizontal": 40.0,
        "vertical": 50.0,
        "next": {
          "type": "frosted_glass",
          "next": {
            "type": "padding",
            "horizontal": 16.0,
            "vertical": 16.0,
            "next": {
              "type": "text"
            }
          }
        }
      }
    }
  }
}''';

const String imageBackgroundTemplate = '''
{
  "type": "image_background",
  "image_base64": null,
  "next": {
    "type": "blur_overlay",
    "blur": 5.0,
    "next": {
      "type": "translucent_overlay",
      "color": 4294967295,
      "opacity": 0.2,
      "next": {
        "type": "page_counter",
        "next": {
          "type": "padding",
          "horizontal": 40.0,
          "vertical": 50.0,
          "next": {
            "type": "text"
          }
        }
      }
    }
  }
}''';
