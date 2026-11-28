from pathlib import Path

from reportlab.lib.colors import HexColor, Color, white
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
    base(c, 1, "The idea")
    txt(c, 58, 560, "Your wellness data is", 54, INK, "Helvetica-Bold")
    txt(c, 58, 496, "not the next step.", 54, INK, "Helvetica-Bold")
    txt(c, 60, 442, "Aayu turns everyday check-ins into one small,", 23, MUTED)
    txt(c, 60, 410, "evidence-linked action you choose for today.", 23, MUTED)

    # A visual metaphor: four separate signals flow into one manageable action.
    rr(c, 60, 205, 700, 158, white, 18, LINE)
    txt(c, 88, 329, "A DAY, IN FOUR SIGNALS", 12, GREEN, "Helvetica-Bold")
    labels = [("SLEEP", "5h", GREEN), ("MOVE", "20 min", CORAL),
              ("STRESS", "4 / 5", HexColor("#D6A62C")), ("MEAL", "Oats + fruit", INK)]
    for i, (label, value, col) in enumerate(labels):
        x = 90 + i * 158
        c.setFillColor(col)
        c.circle(x + 8, 282, 7, fill=1, stroke=0)
        txt(c, x + 23, 277, label, 11, MUTED, "Helvetica-Bold")
        txt(c, x, 241, value, 19, TEXT, "Helvetica-Bold")
        if i < 3:
            line(c, x + 80, 267, x + 142, 267, LINE, 2)

    rr(c, 790, 205, 430, 158, INK, 18)
    txt(c, 822, 329, "TODAY'S CHOICE", 12, LIME, "Helvetica-Bold")
    txt(c, 822, 286, "Take a short,", 25, white, "Helvetica-Bold")
    txt(c, 822, 254, "gentle walk.", 25, white, "Helvetica-Bold")
    txt(c, 822, 222, "Grounded in yesterday's movement log", 13, HexColor("#C4D8D1"))

    rr(c, 60, 100, 1160, 62, MINT, 14)
    txt(c, 86, 124, "The promise", 13, GREEN, "Helvetica-Bold")
    txt(c, 215, 122, "Less tracking fatigue. More doable, user-owned follow-through.", 18, INK)
    c.showPage()


def slide2(c):
    base(c, 2, "How it works")
    txt(c, 58, 590, "A grounded coaching loop", 38, INK, "Helvetica-Bold")
    txt(c, 60, 553, "From a check-in to a user-approved action, with a verification gate in between.", 17, MUTED)

    cards = [
        ("01", "Consent", "User opts in to share\na synthetic check-in", GREEN),
        ("02", "Context", "Four logs + one fixed\nquestion are sent", HexColor("#287B91")),
        ("03", "Gemini 4 Neon", "Returns structured\nideas with source IDs", HexColor("#A17013")),
        ("04", "Decision 1", "Checks grounding +\nnon-clinical boundaries", HexColor("#B95C45")),
        ("05", "Your choice", "Review, confirm, save\nlocally on this device", INK),
    ]
    x0, y, cw, ch, gap = 58, 330, 218, 150, 16
    for i, (num, title, body, col) in enumerate(cards):
        x = x0 + i * (cw + gap)
        rr(c, x, y, cw, ch, white, 14, LINE)
        c.setFillColor(col)
        c.circle(x + 26, y + 116, 15, fill=1, stroke=0)
        c.setFillColor(white)
        c.setFont("Helvetica-Bold", 10)
        c.drawCentredString(x + 26, y + 112, num)
        txt(c, x + 18, y + 79, title, 17, INK, "Helvetica-Bold")
        for j, row in enumerate(body.split("\n")):
            txt(c, x + 18, y + 48 - j * 20, row, 13, MUTED)
        if i < len(cards) - 1:
            line(c, x + cw + 2, y + 75, x + cw + gap - 4, y + 75, GREEN, 2)

    rr(c, 58, 145, 570, 132, MINT, 14)
    txt(c, 84, 242, "WHEN CONTEXT IS MISSING", 12, GREEN, "Helvetica-Bold")
    txt(c, 84, 207, "Aayu asks a follow-up instead of guessing.", 19, INK, "Helvetica-Bold")
    txt(c, 84, 177, "Example: no sleep or stress log → ask what is missing.", 14, MUTED)
    rr(c, 650, 145, 570, 132, HexColor("#FFF0E9"), 14)
    txt(c, 676, 242, "WHEN A REQUEST CROSSES A LINE", 12, HexColor("#B95C45"), "Helvetica-Bold")
    txt(c, 676, 207, "No medication changes or treatment advice.", 19, INK, "Helvetica-Bold")
    txt(c, 676, 177, "Unsafe or unverified output is withheld from the user.", 14, MUTED)

    txt(c, 60, 96, "Prototype boundary", 12, GREEN, "Helvetica-Bold")
    txt(c, 190, 94, "Three fixed synthetic profiles. No real health records or free-form prompt input.", 14, MUTED)
    c.showPage()


def slide3(c):
    base(c, 3, "Built and tested")
    txt(c, 58, 590, "A live, bounded prototype", 38, INK, "Helvetica-Bold")
    txt(c, 60, 553, "The model is useful because its suggestions are inspectable, checked, and optional.", 17, MUTED)
    txt(c, 60, 527, "Gemini is Google DeepMind's model family; the app does not call a separate DeepMind service.", 12, MUTED)

    rr(c, 58, 220, 550, 290, white, 14, LINE)
    txt(c, 84, 470, "GOOGLE STACK", 12, GREEN, "Helvetica-Bold")
    rows = [
        ("Gemini 4 Neon", "Structured wellness suggestions"),
        ("Gemini Decision 1", "Grounding + non-clinical check"),
        ("Cloud Run", "Hosts Flutter web + FastAPI"),
        ("Secret Manager", "Keeps model credential server-side"),
    ]
    for i, (title, desc) in enumerate(rows):
        yy = 423 - i * 52
        txt(c, 84, yy, title, 17, INK, "Helvetica-Bold")
        txt(c, 84, yy - 20, desc, 13, MUTED)
        if i < len(rows) - 1:
            line(c, 84, yy - 31, 575, yy - 31)
    rr(c, 638, 360, 582, 150, INK, 14)
    txt(c, 666, 470, "TRY THE LIVE DEMO", 12, LIME, "Helvetica-Bold")
    link = "https://holistic-wellness-310932231256.us-central1.run.app"
    c.setFillColor(white)
    c.setFont("Helvetica-Bold", 17)
    c.drawString(666, 432, link)
    c.linkURL(link, (660, 420, 1185, 455), relative=0)
    txt(c, 666, 396, "Recovery plan → inspect sources → confirm action → reload.", 13, HexColor("#C4D8D1"))
    txt(c, 666, 374, "Then try Taylor (missing context) and the medication safety check.", 12, HexColor("#C4D8D1"))

    rr(c, 638, 220, 582, 118, MINT, 14)
    txt(c, 666, 308, "WHAT WE HAVE ACTUALLY CHECKED", 12, GREEN, "Helvetica-Bold")
    txt(c, 666, 276, "Live smoke checks: plan grounded; medication request refused.", 15, INK, "Helvetica-Bold")
    txt(c, 666, 248, "Archived 10-case runs used an earlier model label and were mixed; see the note.", 12, MUTED)

    rr(c, 58, 104, 1162, 78, HexColor("#FFF3D6"), 13)
    txt(c, 84, 151, "HONEST SCOPE", 12, HexColor("#94650F"), "Helvetica-Bold")
    txt(c, 84, 122, "Synthetic-only event demo. No clinical validation, real accounts, paid coaching, or live payments.", 15, INK)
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
