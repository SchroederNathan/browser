// Verifies Apple's default web browser and App Store submission criteria against the manifest,
// generated iOS Info.plist / entitlements, native Apple module, and authored Contract views.
// @ref LLP 0002#default-browser
import { expect, test } from 'bun:test';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const root = join(import.meta.dir, '..');
const exactCheckout = resolve(root, '.exact/checkout');

test('app.json declares paired HTTP/HTTPS protocol handlers and web-content-only ATS exception', () => {
  const manifest = JSON.parse(readFileSync(join(root, 'app.json'), 'utf8'));
  const handlers = (manifest.protocol_handlers ?? []) as Array<{ protocol: string; url: string }>;
  expect(handlers).toEqual([
    { protocol: 'http', url: '/open?u=%s' },
    { protocol: 'https', url: '/open?u=%s' },
  ]);
  expect(manifest.host?.ios?.appTransportSecurity).toEqual({
    allowsArbitraryLoadsInWebContent: true,
  });
  expect(manifest.host?.ios?.associatedDomains).toBeUndefined();
  expect(manifest.handle_links).toBeUndefined();
});

test('modules/apple avoids deprecated UIWebView', () => {
  const appleDir = join(root, 'modules/apple');
  const files = readdirSync(appleDir).filter((f) => f.endsWith('.swift'));
  expect(files.length).toBeGreaterThan(0);
  for (const file of files) {
    const source = readFileSync(join(appleDir, file), 'utf8');
    expect(source).not.toContain('UIWebView');
  }
});

test('authored views have no dead placeholder actions or unbuilt controls on screen', () => {
  const appContract = readFileSync(join(root, 'app.contract'), 'utf8');
  const sheetsContract = readFileSync(join(root, 'sheets.contract'), 'utf8');
  expect(appContract).not.toMatch(/\baction\s+later\b/);
  expect(sheetsContract).not.toContain('testId="voice"');
  expect(sheetsContract).not.toContain('id="menu-reader"');
  expect(sheetsContract).not.toContain('id="menu-translate"');
});

test('generated iOS Info.plist and entitlements meet Apple default-browser requirements', async () => {
  if (!existsSync(join(exactCheckout, 'scripts/app.mjs'))) return;
  const { resolveApp } = await import(join(exactCheckout, 'scripts/app.mjs'));
  const { infoPlist, entitlements } = await import(join(exactCheckout, 'host/apple/build.mjs'));

  const app = resolveApp(root);
  const currentPlist = infoPlist(app, true, { distributed: true });

  // Cleartext HTTP loads allowed in WKWebView only (never global NSAllowsArbitraryLoads).
  expect(currentPlist).toContain('<key>NSAllowsArbitraryLoadsInWebContent</key><true/>');
  expect(currentPlist).not.toContain('<key>NSAllowsArbitraryLoads</key>');

  // No restricted privacy usage keys that conflict with com.apple.developer.web-browser.
  for (const prohibited of [
    'NSPhotoLibraryUsageDescription',
    'NSContactsUsageDescription',
    'NSCalendarsUsageDescription',
    'NSRemindersUsageDescription',
  ]) {
    expect(currentPlist).not.toContain(prohibited);
  }

  // Simulate flipping host.ios.webBrowser=true once Apple approves the managed entitlement.
  const approvedApp = {
    ...app,
    manifest: {
      ...app.manifest,
      host: {
        ...app.manifest.host,
        ios: { ...app.manifest.host.ios, webBrowser: true },
      },
    },
  };
  const browserPlist = infoPlist(approvedApp, true, { distributed: true });
  const browserEntitlements = entitlements(approvedApp, 'TEAMID1234', false, null, { distributed: true });

  expect(browserPlist).toContain('<key>CFBundleURLTypes</key>');
  expect(browserPlist).toContain('<key>CFBundleTypeRole</key><string>Viewer</string>');
  expect(browserPlist).toContain('<string>http</string><string>https</string>');
  expect(browserPlist).toContain('<key>ExactProtocolHandlers</key>');
  expect(browserEntitlements).toContain('<key>com.apple.developer.web-browser</key><true/>');
  // Browsers with com.apple.developer.web-browser must not claim Universal Links.
  expect(browserEntitlements).not.toContain('com.apple.developer.associated-domains');
});
