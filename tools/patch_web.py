#!/usr/bin/env python3
"""Vá thư mục web do `flutter create` tạo ra: đặt tên, tiếng Việt và thêm pdf.js cho gói printing."""
import json
import re
import sys

root = sys.argv[1] if len(sys.argv) > 1 else "web"

# --- index.html
p = f"{root}/index.html"
s = open(p, encoding="utf-8").read()
s = re.sub(r"<html[^>]*>", '<html lang="vi">', s, count=1)
s = re.sub(r"<title>.*?</title>", "<title>Khái toán XD</title>", s, count=1, flags=re.S)
s = re.sub(r'(<meta name="description" content=")[^"]*(")', r"\1Khái toán XD - báo giá thiết kế, thi công và quản lý công trình\2", s, count=1)
s = re.sub(r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")', r"\1Khái toán XD\2", s, count=1)
PDFJS = """  <!-- pdf.js: gói printing cần để xem trước PDF trên trình duyệt -->
  <script src="//cdnjs.cloudflare.com/ajax/libs/pdf.js/3.4.120/pdf.min.js"></script>
  <script type="text/javascript">
    pdfjsLib.GlobalWorkerOptions.workerSrc = "//cdnjs.cloudflare.com/ajax/libs/pdf.js/3.4.120/pdf.worker.min.js";
  </script>
"""
if "pdf.min.js" not in s:
    s = s.replace("</head>", PDFJS + "</head>", 1)
if "pdf.min.js" not in s or 'lang="vi"' not in s:
    sys.exit("Không vá được index.html")
open(p, "w", encoding="utf-8").write(s)

# --- logo
import shutil
shutil.copytree("web_res", root, dirs_exist_ok=True)

# --- manifest.json
p = f"{root}/manifest.json"
m = json.load(open(p, encoding="utf-8"))
m["name"] = "Khái toán XD"
m["short_name"] = "Khái toán XD"
m["description"] = "Báo giá thiết kế, thi công và quản lý công trình"
open(p, "w", encoding="utf-8").write(json.dumps(m, ensure_ascii=False, indent=2))
print("Đã vá", root)
