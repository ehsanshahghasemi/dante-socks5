Dante SOCKS5 Proxy Manager (pro)

English | فارسی

🇬🇧 English Guide

A lightweight, secure, and interactive shell script to install, configure, and manage Dante SOCKS5 Proxy on Linux servers (Ubuntu, Debian, CentOS, RHEL, Rocky, AlmaLinux).

🚀 Features

Automated Installation: Detects system dependencies and sets up Dante SOCKS5 automatically on the first run.

No Reinstallation Needed: Skips installation on subsequent runs and opens the management menu directly.

Smart Port Detection: Dynamically scans for an open port starting from 1080 to prevent port conflicts.

Advanced User Management:

Create new users with custom credentials or generate random secure ones.

List all active SOCKS5 users with ready-to-copy standard format (user:pass@ip:port).

Safely delete existing users without disrupting other active connections (no service restart required).

Enhanced Security: Proxy users are created with non-interactive shells (nologin) to prevent unauthorized SSH access.

Fast IP Discovery: Automatically fetches both public IPv4 and IPv6 addresses.

⚡ One-Click Installation & Run

You can copy the entire command below with one click using the copy button on the top right of the box:

curl -sL [https://raw.githubusercontent.com/ehsanshahghasemi/dante-socks5/main/pro](https://raw.githubusercontent.com/ehsanshahghasemi/dante-socks5/main/pro) -o pro && chmod +x pro && mv pro /usr/local/bin/ && pro


💻 How to Run in the Future

Once installed, simply type the following command from any directory on your server:

pro


📋 Supported OS

Ubuntu 20.04 / 22.04 / 24.04+

Debian 10 / 11 / 12+

CentOS / RHEL / Rocky Linux / AlmaLinux / Fedora

🇮🇷 راهنمای فارسی

یک اسکریپت شل سبک، امن و تعاملی برای نصب، پیکربندی و مدیریت پروکسی Dante SOCKS5 روی سرورهای لینوکس (اوبونتو، دبیان، سنت‌او‌اس، ردهت، راکی لینوکس، آلمالینوکس).

🚀 قابلیت‌ها

نصب خودکار و هوشمند: شناسایی وابستگی‌های سیستم و راه‌اندازی خودکار پروکسی دانته در اولین اجرا.

عدم نیاز به نصب مجدد: رد کردن مراحل نصب در دفعات بعدی و ورود مستقیم به منوی مدیریت سرور.

تشخیص هوشمند پورت: جستجوی خودکار برای پیدا کردن پورت خالی از شماره 1080 به بالا جهت جلوگیری از تداخل پورت‌ها.

مدیریت پیشرفته کاربران:

ساخت کاربر جدید به همراه مشخصات سفارشی یا تولید رمزهای تصادفی و بسیار امن.

نمایش لیست تمام کاربران فعال با فرمت استاندارد آماده کپی (user:pass@ip:port).

حذف ایمن کاربران فعال بدون نیاز به ریستارت سرویس و بروز قطعی برای سایر کاربران.

امنیت ارتقایافته: ساخت کاربران با شل غیرفعال (nologin) جهت جلوگیری از دسترسی غیرمجاز به SSH سرور.

یافتن سریع آی‌پی: دریافت خودکار آی‌پی‌های عمومی IPv4 و IPv6 سرور.

⚡ نصب و اجرای سریع با یک دستور

می‌توانید کل دستور زیر را با یک کلیک از طریق دکمه کپی در گوشه سمت راست کادر کپی کنید:

curl -sL [https://raw.githubusercontent.com/ehsanshahghasemi/dante-socks5/main/pro](https://raw.githubusercontent.com/ehsanshahghasemi/dante-socks5/main/pro) -o pro && chmod +x pro && mv pro /usr/local/bin/ && pro


💻 نحوه اجرا در دفعات بعدی

پس از اولین نصب، در هر پوشه‌ای از سرور که هستید، کافی است دستور زیر را تایپ کنید تا منوی مدیریت باز شود:

pro


📋 سیستم‌عامل‌های پشتیبانی شده

اوبونتو (Ubuntu) نسخه‌های 20.04 / 22.04 / 24.04 و جدیدتر

دبیان (Debian) نسخه‌های 10 / 11 / 12 و جدیدتر

CentOS / RHEL / Rocky Linux / AlmaLinux / Fedora
