# Duo Touch Play

This fork of Moonlight for iOS adds a Duo touch mode for a Windows host that
uses the F13/F14 camera convention. The normal Touchpad and Touchscreen
options remain available in Settings. For provisioned builds, enable Tailscale on the enrolled phone, run Connect
Duo on the PC once, and tap My PC. Only the public client certificate is
transferred. The client verifies the pinned host over authenticated HTTPS
before opening the app list. Other hosts use standard Moonlight pairing.
Leave the host admin page on localhost.

Open the inner display before starting a stream. The defaults are Fit,
2560 × 1440, 60 fps, 30 Mbps. Fit keeps edge controls visible on a 16:9 host.
Reduce the bitrate and resolution for slow remote links. If the host is
already configured to match the inner screen, choose the display resolution
in Settings to make more use of the screen.

* Tap or hold with one finger for a left click or a sustained press.
  A drag follows the current host camera mode. Holds never synthesize Back.
* On an unobstructed camera surface, move two fingers together to pan or
  spread them apart to zoom in. The first movement beyond six points locks
  that gesture. Lift both fingers before starting the next one.
* The handler uses ordinary Sunshine input. It holds F13 for pan or F14 for
  zoom with the left button and sends the transformed absolute pointer.
  These overrides require the matching Windows plugin. Other programs may
  bind those keys. Use Touchscreen for standard Moonlight behavior.
* Margins reject new touches. During a drag the virtual pointer is limited
  to the video edges. Start near the center for the largest zoom range.

The simulator debug launch argument --duo-tests runs synthetic handler
checks without networking. A successful run writes Documents/duo-test.
These tests do not exercise the Windows input path or a physical device.
