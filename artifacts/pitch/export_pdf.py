from pathlib import Path

from reportlab.lib.colors import HexColor, white
from reportlab.pdfgen.canvas import Canvas

OUT = Path(__file__).parent / "Holistic-Wellness-Gemini-Sprint-Pitch.pdf"
W, H = 1280, 720
INK = HexColor("#143C35")
GREEN = HexColor("#147B68")
MINT = HexColor("#E7F5EF")
LIME = HexColor("#D9F26A")
CORAL = HexColor("#F28C67")
TEXT = HexColor("#20302D")
MUTED = HexColor("#64736E")
LINE = HexColor("#DCE7E2")
PAPER = HexColor("#F7FAF8")


def rr(c, x, y, w, h, fill, radius=14, stroke=None):
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.roundRect(x, y, w, h, radius, fill=1, stroke=bool(stroke))


def txt(c, x, y, text, size=16, color=TEXT, font="Helvetica"):
    c.setFillColor(color)
    c.setFont(font, size)
    c.drawString(x, y, text)


def right(c, x, y, text, size=14, color=MUTED):
    c.setFillColor(color)
    c.setFont("Helvetica", size)
    c.drawRightString(x, y, text)


def line(c, x1, y1, x2, y2, color=LINE, width=1):
    c.setStrokeColor(color)
    c.setLineWidth(width)
    c.line(x1, y1, x2, y2)


def base(c, n, label):
    c.setFillColor(PAPER)
    c.rect(0, 0, W, H, fill=1, stroke=0)
    txt(c, 56, 674, "AAYU  /  HOLISTIC WELLNESS", 12, GREEN, "Helvetica-Bold")
    right(c, W - 56, 674, label.upper(), 11, MUTED)
    line(c, 56, 650, W - 56, 650)
    txt(c, 56, 26, "GOWTHAM RAMSCHANDRA  ·  HEALTH THEME", 10, MUTED)
    right(c, W - 56, 26, f"GEMINI 4 SPRINTS  /  {n:02d}", 10, MUTED)


def slide1(c):
    base(c, 1, "Coach growth")
    txt(c, 58, 570, "Coach expertise,", 50, INK, "Helvetica-Bold")
    txt(c, 58, 512, "packaged to grow.", 50, INK, "Helvetica-Bold")
    txt(c, 60, 464, "Aayu helps wellness coaches turn one-to-one know-how", 20, MUTED)
    txt(c, 60, 435, "into clear offers, group programs, and repeatable delivery.", 20, MUTED)
    rr(c, 60, 174, 760, 220, white, 16, LINE)
    txt(c, 88, 360, "A COACH'S SERVICE LADDER", 12, GREEN, "Helvetica-Bold")
    line(c, 88, 337, 792, 337)
    for x, label in [(88, "LAYER"), (310, "EXAMPLE PRICE"), (493, "MEMBERS"), (652, "GROSS / MO")]:
        txt(c, x, 310, label, 11, MUTED, "Helvetica-Bold")
    rows = [("Solo Coach", "INR 999", "20", "INR 19,980", GREEN),
            ("Growth Coach", "INR 3,999", "8", "INR 31,992", CORAL),
            ("Wellness Studio", "INR 9,999", "2", "INR 19,998", HexColor("#B58A22"))]
    for i, (name, price, members, gross, color) in enumerate(rows):
        yy = 280 - i * 46
        c.setFillColor(color)
        c.circle(94, yy + 3, 5, fill=1, stroke=0)
        txt(c, 108, yy - 3, name, 15, INK, "Helvetica-Bold")
        txt(c, 310, yy - 3, price, 14, TEXT)
        txt(c, 514, yy - 3, members, 14, TEXT)
        txt(c, 652, yy - 3, gross, 14, INK, "Helvetica-Bold")
    rr(c, 850, 174, 370, 220, INK, 16)
    txt(c, 882, 352, "ILLUSTRATIVE GROSS / MONTH", 11, LIME, "Helvetica-Bold")
    txt(c, 882, 286, "INR 71,970", 36, white, "Helvetica-Bold")
    txt(c, 882, 248, "Coach-adjusted member mix", 16, HexColor("#D7E8E0"))
    txt(c, 882, 214, "Not a forecast or income promise", 12, HexColor("#D7E8E0"))
    rr(c, 60, 92, 1160, 54, MINT, 13)
    txt(c, 84, 113, "Clear offers", 15, INK, "Helvetica-Bold")
    txt(c, 220, 113, "More repeatable delivery", 15, INK, "Helvetica-Bold")
    txt(c, 479, 113, "More time for human coaching", 15, INK, "Helvetica-Bold")
    txt(c, 84, 96, "Gross excludes fees, taxes, costs, refunds, churn and capacity limits.", 11, MUTED)
    c.showPage()


def slide2(c):
    base(c, 2, "Gemini workbenches")
    txt(c, 58, 590, "Nine Gemini workbenches. Three coach layers.", 34, INK, "Helvetica-Bold")
    txt(c, 60, 553, "Each draft is built to be edited, delivered, and owned by the coach.", 17, MUTED)
    cards = [
        ("01  SOLO COACH", "INR 999 / month example", GREEN,
         [("Offer Architect", "Package your expertise"),
          ("Check-in Composer", "Create repeatable accountability"),
          ("Session Builder", "Draft reusable session outlines")]),
        ("02  GROWTH COACH", "INR 3,999 / month example", HexColor("#287B91"),
         [("Cohort Blueprint", "Structure group delivery"),
          ("Retention Writer", "Re-engage with care"),
          ("Referral Designer", "Invite ethical word of mouth")]),
        ("03  WELLNESS STUDIO", "INR 9,999 / month example", HexColor("#B58A22"),
         [("Service Ladder", "Clarify offer boundaries"),
          ("Capacity Playbook", "Plan a repeatable rhythm"),
          ("Workplace Pitch", "Package a team program")]),
    ]
    for i, (title, price, col, tools) in enumerate(cards):
        x, y, cw, ch = 58 + i * 387, 204, 370, 294
        rr(c, x, y, cw, ch, white, 14, LINE)
        c.setFillColor(col)
        c.roundRect(x, y + ch - 62, cw, 62, 14, fill=1, stroke=0)
        c.rect(x, y + ch - 62, cw, 14, fill=1, stroke=0)
        txt(c, x + 20, y + ch - 30, title, 16, white, "Helvetica-Bold")
        txt(c, x + 20, y + ch - 51, price, 12, HexColor("#F4FAF6"))
        for j, (tool, desc) in enumerate(tools):
            yy = y + ch - 105 - j * 66
            txt(c, x + 20, yy, tool, 15, INK, "Helvetica-Bold")
            txt(c, x + 20, yy - 21, desc, 12, MUTED)
            if j < 2:
                line(c, x + 20, yy - 33, x + cw - 20, yy - 33)
    rr(c, 58, 100, 1164, 74, MINT, 13)
    txt(c, 80, 148, "LIVE IN THE SHOWCASE", 11, GREEN, "Helvetica-Bold")
    txt(c, 80, 122, "Select a layer → choose a Gemini workflow → get a structured coach-ready draft.", 16, INK)
    txt(c, 80, 104, "Only specialty + tool choice are sent. No client identifiers or health records.", 11, MUTED)
    c.showPage()


def slide3(c):
    base(c, 3, "Research and trust")
    txt(c, 58, 590, "Gemini does the busywork. The coach owns the relationship.", 31, INK, "Helvetica-Bold")
    txt(c, 60, 553, "Research-informed design, a live model call, and a visible human decision point.", 16, MUTED)
    flow = [("SPECIALTY", "Coach selects a field", GREEN),
            ("GEMINI 4 NEON", "Structured task draft", HexColor("#287B91")),
            ("GUARDRAILS", "Schema + claim checks", HexColor("#B95C45")),
            ("COACH REVIEW", "Edit before delivery", INK)]
    for i, (title, desc, col) in enumerate(flow):
        x = 58 + i * 292
        rr(c, x, 414, 264, 104, white, 13, LINE)
        c.setFillColor(col)
        c.circle(x + 25, 481, 8, fill=1, stroke=0)
        txt(c, x + 44, 476, title, 12, col, "Helvetica-Bold")
        txt(c, x + 20, 447, desc, 13, MUTED)
        if i < 3:
            line(c, x + 266, 464, x + 288, 464, GREEN, 2)
    rr(c, 58, 184, 550, 198, white, 14, LINE)
    txt(c, 82, 350, "RESEARCH GUIDES THE DESIGN", 12, GREEN, "Helvetica-Bold")
    txt(c, 82, 319, "The Anatomy of a Personal Health Agent", 16, INK, "Helvetica-Bold")
    txt(c, 82, 296, "Modular roles → separate generation and review.", 13, MUTED)
    txt(c, 82, 260, "Towards Better Health Conversations", 16, INK, "Helvetica-Bold")
    txt(c, 82, 237, "Context-seeking → ask when the demo lacks a signal.", 13, MUTED)
    txt(c, 82, 205, "Research inspires design; it does not validate Aayu.", 11, HexColor("#94650F"), "Helvetica-Bold")
    rr(c, 638, 184, 584, 198, INK, 14)
    txt(c, 664, 350, "LIVE DEMO", 12, LIME, "Helvetica-Bold")
    link = "https://holistic-wellness-310932231256.us-central1.run.app"
    c.setFillColor(white)
    c.setFont("Helvetica-Bold", 15)
    c.drawString(664, 319, link)
    c.linkURL(link, (660, 308, 1190, 340), relative=0)
    txt(c, 664, 282, "Coach Studio: model a service mix + generate a live Gemini draft.", 13, HexColor("#D7E8E0"))
    txt(c, 664, 256, "Coach reviews and adapts every output before sharing.", 12, HexColor("#D7E8E0"))
    txt(c, 664, 218, "Cloud Run · Secret Manager · Gemini API", 12, HexColor("#D7E8E0"), "Helvetica-Bold")
    txt(c, 664, 196, "Example revenue is gross, not guaranteed.", 10, HexColor("#D7E8E0"))
    rr(c, 58, 100, 1164, 58, HexColor("#FFF3D6"), 13)
    txt(c, 82, 134, "GEMINI MODEL FAMILY BY GOOGLE DEEPMIND", 11, HexColor("#94650F"), "Helvetica-Bold")
    txt(c, 82, 111, "No endorsement claim, clinical validation, payment claim, or promised earnings.", 14, INK)
    c.showPage()


def main():
    canvas = Canvas(str(OUT), pagesize=(W, H), pageCompression=1)
    canvas.setTitle("Holistic Wellness: Aayu | Gemini 4 Sprints")
    canvas.setAuthor("Gowtham Ramschandra")
    slide1(canvas)
    slide2(canvas)
    slide3(canvas)
    canvas.save()
    assert OUT.stat().st_size > 5_000
    print(f"Created three-slide pitch: {OUT}")


if __name__ == "__main__":
    main()
