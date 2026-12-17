"""Run against the local CI container, using an intercepted API response."""

from playwright.sync_api import expect, sync_playwright

with sync_playwright() as playwright:
    browser = playwright.chromium.launch()
    for width in (390, 1280):
        page = browser.new_page(
            viewport={"width": width, "height": 900},
            permissions=["clipboard-read", "clipboard-write"],
        )
        page.route(
            "**/shorten",
            lambda route: route.fulfill(
                json={"short": "8198d1ba", "url": "https://example.org/"}
            ),
        )
        page.goto("http://127.0.0.1:8080/")
        page.screenshot(path=f"preview-{width}.png", full_page=True)
        page.get_by_label("Long URL").fill("https://example.org/")
        page.get_by_role("button", name="Shorten").click()
        expect(page.get_by_role("link", name="/8198d1ba")).to_have_attribute(
            "href", "http://127.0.0.1:8080/8198d1ba"
        )
        page.get_by_role("button", name="Copy").click()
        expect(page.get_by_role("status")).to_have_text("Link copied.")
        assert (
            page.evaluate("navigator.clipboard.readText()")
            == "http://127.0.0.1:8080/8198d1ba"
        )
        page.get_by_role("button", name="Use dark mode").click()
        page.reload()
        expect(page.get_by_role("button", name="Use light mode")).to_be_visible()
        expect(page.get_by_role("link", name="/8198d1ba")).to_be_visible()
        assert page.evaluate("document.documentElement.scrollWidth") <= width
        page.screenshot(path=f"preview-dark-{width}.png", full_page=True)
        page.get_by_role("button", name="Clear history").click()
        expect(page.get_by_text("No links yet")).to_be_visible()
        page.close()
    browser.close()
