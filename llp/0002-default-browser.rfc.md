# LLP 0002: Default browser links

## Default browser

Exact Browser leaves `host.ios.webBrowser` off until its distribution profile grants the entitlement,
so TestFlight builds do not request it or register as the system browser. The manifest retains the
matching `http` and `https` protocol handlers at `/open?u=%s`. The two handlers are intentionally paired:
iOS treats them as the browser role, and Exact delivers the complete incoming URL in the `u` query
parameter.

`host.ios.appTransportSecurity.allowsArbitraryLoadsInWebContent` is enabled so iOS `WKWebView` tabs can
navigate to and render cleartext `http://` destinations (required by Apple's default browser criteria)
while keeping native `URLSession` requests under App Transport Security.

An incoming link opens in the current regular tab. If there is no current tab, or the current tab is a
private tab, it creates a regular tab. Opening an incoming link dismisses any active tab grid, sheet,
find bar, or alert so the destination renders immediately. Only `http://` and `https://` URLs are
accepted (matched case-insensitively and normalized to lowercase schemes). After consuming the route,
the app replaces `/open` with `/` so a browser link does not leave an extra internal route in the app's
navigation history, and deduplicates by navigation entry ID so reopening the same URL works every time.
The web build does not register these handlers.

Apple approval of `com.apple.developer.web-browser` and a provisioning profile that grants it are release
requirements; manifest configuration alone is not sufficient.
