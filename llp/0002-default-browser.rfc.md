# LLP 0002: Default browser links

## Default browser

Exact Browser opts into iOS's managed browser capability through `host.ios.webBrowser` and declares
matching `http` and `https` protocol handlers at `/open?u=%s`. The two handlers are intentionally paired:
iOS treats them as the browser role, and Exact delivers the complete incoming URL in the `u` query
parameter.

An incoming link opens in the current tab. If there is no current tab, it creates a regular tab. After
consuming the URL, the app replaces the protocol-handler route with `/` so a browser link does not leave an
extra internal route in the app's navigation history. The web build does not register these handlers.

Apple approval of `com.apple.developer.web-browser` and a provisioning profile that grants it are release
requirements; manifest configuration alone is not sufficient.
