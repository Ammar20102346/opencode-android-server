# OpenCode Server على أندرويد (بدون روت وبدون كمبيوتر)

[English](README.md) | العربية

تشغيل **OpenCode 2** كسيرفر خلفية على تلفون أندرويد عبر **Termux + Alpine (proot-distro)**، والاتصال به من تطبيق **OpenCode Mobile** الرسمي محلياً — بدون روت، وبدون VPN، وبدون wake-lock دائم.

```text
التلفون
├── تطبيق OpenCode Mobile  ──HTTP──▶  http://127.0.0.1:4096
│                                          │
└── Termux                                  ▼
    └── Alpine Linux (proot، بدون روت)
        └── opencode serve + مشاريعك في /root/code
```

مجرّب على: **Honor X9c (Android 16, ARM64)**، Termux 0.119 (F-Droid)، Alpine 3.25، OpenCode **2.7.0**.

---

## المتطلبات

- تلفون **ARM64**، أندرويد 10+.
- ~2GB مساحة حرة، ويفضّل 4GB+ RAM.
- **Termux + Termux:Boot + Termux:Widget من نفس المصدر** (يفضّل [F-Droid](https://f-droid.org/packages/com.termux/)). لا تخلط بين نسخة Google Play وإضافات F-Droid — لازم نفس التوقيع عشان تشتغل الإضافات.
- [OpenCode Mobile](https://play.google.com/store/apps/details?id=ai.opencode.mobilecode) من Google Play.
- مزوّد نماذج مربوط في OpenCode (`/connect` أو API key).

---

## التثبيت

### 1) السيرفر (من Termux)

```bash
pkg install -y curl
curl -fsSL -o install.sh https://raw.githubusercontent.com/Ammar20102346/opencode-android-server/main/scripts/install.sh
bash install.sh
```

السكربت يثبّت Alpine وOpenCode، ينشئ باسورد عشوائي، يجهّز سكربتات التشغيل والاختصارات، ويشغّل السيرفر. في النهاية يطبع:

```text
Server URL : http://127.0.0.1:4096
Username   : opencode
Password   : <48 hex chars>
```

### 2) منع تجميد Termux (مهم — بدون VPN وبدون wake-lock)

أندرويد يجمّد Termux بالخلفية بعد فترة، فيتوقف السيرفر عن الرد إلا إذا فتحت Termux. الحل من الكمبيوتر عبر **ADB** (مرة واحدة):

```bash
# فعّل خيارات المطور + تصحيح أخطاء USB على التلفون ثم وصّله بالكمبيوتر
bash scripts/adb-setup.sh
```

أو يدوياً:

```bash
adb shell settings put global cached_apps_freezer disabled
adb shell cmd deviceidle whitelist +com.termux
adb shell cmd deviceidle whitelist +ai.opencode.mobilecode
adb shell am set-standby-bucket com.termux active
adb shell am set-standby-bucket ai.opencode.mobilecode active
adb shell cmd appops set com.termux RUN_ANY_IN_BACKGROUND allow
adb shell cmd appops set ai.opencode.mobilecode RUN_ANY_IN_BACKGROUND allow
adb shell appops set com.termux SYSTEM_ALERT_WINDOW allow
```

- تعطيل `cached_apps_freezer` يخلي Termux جاهز بالذاكرة بدل ما يتجمّد؛ التلفون يظل ينام طبيعياً (Doze شغال) والفرق على البطارية شبه معدوم.
- `SYSTEM_ALERT_WINDOW` مطلوب لـ Termux:Widget عشان يشغّل الاختصارات من الخلفية.
- لا يوجد خيار رسمي لتعطيل التجميد لتطبيق واحد فقط.

### 3) ربط تطبيق OpenCode

في التطبيق: **☰ ← Manage Servers… ← Add server / Enter a Server Manually**:

| الحقل | القيمة |
|---|---|
| Server address | `http://127.0.0.1:4096` |
| Username | `opencode` |
| Password | ناتج `cat ~/.local/share/opencode-mobile/server-password` |

بعد الحفظ، التطبيق يتصل تلقائياً في كل مرة — على أي واي فاي أو بيانات، بدون VPN وبدون ما يتغير العنوان.

> **لماذا لا QR؟** تطبيق OpenCode الرسمي يرفض أكواد الربط التي عنوانها الوحيد `localhost`/`127.0.0.1`. عنوان LAN يتغير مع DHCP/MAC العشوائي. الإدخال اليدوي لمرة واحدة هو الحل الثابت.

### 4) التشغيل التلقائي بعد إعادة التشغيل

- افتح **Termux:Boot** مرة واحدة.
- السكربت `~/.termux/boot/oc-autostart` يشغّل `sshd` (إن وُجد) والسيرفر.
- إعدادات Battery → **Unrestricted** لـ Termux، ومن **App launch / التشغيل التلقائي** فعّل: Auto-launch + Secondary launch + Run in background.
- بعض واجهات OEM تؤجل بث الإقلاع؛ لو ما اشتغل السيرفر بعد الريستارت، اضغط اختصار **OpenCode** (تحت) أو افتح Termux مرة.

### 5) اختصار 1×1 على الشاشة الرئيسية (اختياري)

السكربتات جاهزة:
- `~/.termux/widget/dynamic_shortcuts/OpenCode` — يشغّل السيرفر ويفتح التطبيق.
- `~/.shortcuts/OpenCode` — نفس الشيء (اختصار عادي).
- `~/.shortcuts/tasks/oc-start` — يشغّل السيرفر بالخلفية بدون فتح التطبيق.

الخطوات:
1. تأكد من منح Termux صلاحية **Display over other apps** (نفّذها `adb-setup.sh`).
2. افتح تطبيق **Termux:Widget** ← **CREATE SHORTCUTS**.
3. اضغط مطولاً على أيقونة **Termux:Widget** ← اسحب **OpenCode** إلى الشاشة الرئيسية (1×1).
4. اضغطه → السيرفر يشتغل والتطبيق يفتح متصلاً.

---

## الاستخدام اليومي

```bash
~/bin/oc-ctl status          # حالة السيرفر + فحص /api/info
~/bin/oc-ctl start           # تشغيل بالخلفية
~/bin/oc-ctl stop
~/bin/oc-ctl restart
~/bin/oc-ctl logs 80
```

أو من Alpine:

```bash
proot-distro login alpine --bind "$HOME:/host" -- bash -lc 'cd /root/code && opencode'
```

طلب لمرة واحدة (يعمل أيضاً عبر SSH):

```bash
proot-distro login alpine -- bash -lc 'cd /root/code && OPENCODE_PASSWORD="$(cat /host/.local/share/opencode-mobile/server-password)" opencode --server http://127.0.0.1:4096 run "اشرح المشروع"'
```

### SSH (اختياري)

```bash
pkg install -y openssh
mkdir -p ~/.ssh && chmod 700 ~/.ssh
# أضف مفتاحك العام إلى ~/.ssh/authorized_keys (chmod 600)
sshd    # منفذ 8022
```

للوصول عن بُعد استخدم Tailscale — لا تفتح 8022 أو 4096 للإنترنت. إذا شغّلت Tailscale فالتطبيق يقدر يستخدم اسم الجهاز في Tailscale بدل `127.0.0.1`، لكنه غير مطلوب للعمل المحلي.

---

## البطارية

- **بدون wake-lock**: التلفون ينام طبيعياً لما تطفي الشاشة، والسيرفر يستجيب عند فتح التطبيق (بعد تعطيل التجميد).
- **بدون VPN**: لا حاجة لـ Tailscale للاتصال المحلي.
- إذا أندرويد قتل Termux بعد نوم طويل: اضغط اختصار OpenCode (أو افتح Termux) — يرجع السيرفر فوراً.

---

## الأمان

- السيرفر يعمل على `0.0.0.0` محمياً بباسورد Basic-Auth عشوائي (48 hex).
- للاقتصار على التلفون فقط: غيّر `--hostname 0.0.0.0` إلى `--hostname 127.0.0.1` في `~/bin/oc-app-server`.
- الباسورد محفوظ في `~/.local/share/opencode-mobile/server-password` (صلاحيات 600) ولا يظهر في `ps`.
- لا تنشر المنفذ 4096 أو 8022 على الإنترنت. للوصول الخارجي استخدم Tailscale أو نفق (Cloudflare Tunnel / OpenTunnel).
- للـ SSH: مفاتيح فقط، وعطّل تسجيل الدخول بالباسورد.

---

## استكشاف الأخطاء

| المشكلة | الحل |
|---|---|
| `curl: (6) Could not resolve host` داخل Alpine | `printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf` ثم أعد المحاولة، أو استخدم `curl -4`. |
| `opencode: command not found` | تأكد من `/usr/local/bin/opencode --version`. |
| `Error loading shared library` | `apk add libstdc++ libgcc`. |
| التطبيق لا يتصل | `~/bin/oc-ctl status`؛ تأكد Username `opencode` والباسورد؛ جرّب `http://127.0.0.1:4096`. |
| يفصل بعد الخلفية/النوم | نفّذ `adb-setup.sh` (تعطيل `cached_apps_freezer`). |
| Termux:Widget خطأ `Creating directory ... failed` | Termux والإضافات من مصدر مختلف — ثبّتها كلها من F-Droid. |
| Termux:Widget لا يشغّل الاختصار | امنح Termux صلاحية Display over other apps: `adb shell appops set com.termux SYSTEM_ALERT_WINDOW allow`. |
| توقف السيرفر بعد الإقلاع | افتح Termux:Boot مرة، أو اضغط اختصار OpenCode؛ تأكد من سماحيات الخلفية/البطارية. |
| `Port 4096 in use` | `~/bin/oc-ctl stop` ثم `~/bin/oc-ctl start`. |
| `proot error: execve("/bin/sh")` | شغّلت الأمر داخل Alpine؛ اخرج بـ `exit` إلى Termux. |

سجلات:
- `~/.local/share/opencode-mobile/server.log` (Termux)
- `/root/.local/share/opencode/log/` (داخل Alpine)
- فحص: `curl -u "opencode:$(cat ~/.local/share/opencode-mobile/server-password)" http://127.0.0.1:4096/api/info`

---

## إلغاء التثبيت

```bash
~/bin/oc-ctl stop
rm -rf ~/bin/oc-app-server ~/bin/oc-ctl ~/.termux/boot/oc-autostart \
       ~/.termux/widget/dynamic_shortcuts/OpenCode ~/.shortcuts/OpenCode ~/.shortcuts/tasks/oc-start \
       ~/.local/share/opencode-mobile
proot-distro remove alpine
```

وأزل بلوك التشغيل التلقائي من `~/.bashrc`. لإعادة التجميد: `adb shell settings put global cached_apps_freezer default`.

---

## الملفات

- [`scripts/install.sh`](scripts/install.sh) — تثبيت كامل.
- [`scripts/adb-setup.sh`](scripts/adb-setup.sh) — ضبط ADB (تجميد + استثناءات + صلاحية الاختصار).
- [`scripts/oc-app-server`](scripts/oc-app-server) — إطلاق السيرفر داخل Alpine.
- [`scripts/oc-ctl`](scripts/oc-ctl) — start/stop/restart/status/logs.
- [`scripts/oc-autostart`](scripts/oc-autostart) — خطاف Termux:Boot.

## الرخصة

MIT — انظر [LICENSE](LICENSE).
