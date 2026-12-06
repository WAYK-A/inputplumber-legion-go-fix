# Нативный фикс гироскопа и контроллеров InputPlumber для Lenovo Legion Go (83E1)
# InputPlumber Native Gyroscope & Controller Fix for Lenovo Legion Go (83E1)

---

## 🇷🇺 Русская версия

Полное решение: нативный HID-драйвер, патч, конфигурационные профили и скрипты для полноценного плавного гироскопа 200 Гц и прицеливания движением на **Lenovo Legion Go** через **InputPlumber**, с поддержкой **DualSense (DS5)** и **Steam Deck (`deck-uhid`)**.

Включает нативный драйвер, считывающий IMU съёмного правого контроллера напрямую через `hidraw`, в обход ограничений «планшетного» датчика.

Работает в Desktop Mode и Gamescope (Game Mode) на Arch Linux, CachyOS, Bazzite, ChimeraOS и других дистрибутивах, а также на **Valve SteamOS 3.9.x**.

### 🍃 Пользователи SteamOS 3.9.x (Legion Go + Valve SteamOS)

Этот форк добавляет **установщик, не требующий `steamos-readonly disable`**: пропатченный бинарник лежит в `~/legion-go-gyro-fix/`, а штатный `inputplumber.service` перенаправляется на него через systemd-override. Системный раздел не затрагивается, обновления SteamOS фикс не откатывают.

```bash
bash install-steamos.sh      # установка (конфиг, udev-правила, override сервиса)
python3 ~/legion-go-gyro-fix/test-gyro.py   # проверка Pitch/Yaw/Roll в реальном времени
bash ~/legion-go-gyro-fix/uninstall-steamos.sh   # полный откат
```

Готовый архив для SteamOS прикреплён к [GitHub Releases](https://github.com/WAYK-A/inputplumber-legion-go-fix/releases). Воспроизводимая сборка — в [BUILD.md](BUILD.md), контрольные суммы — в [SHA256SUMS](SHA256SUMS). Причина проблемы и статус апстрима: [ShadowBlip/InputPlumber#678](https://github.com/ShadowBlip/InputPlumber/issues/678), [ValveSoftware/SteamOS#2440](https://github.com/ValveSoftware/SteamOS/issues/2440).

### 🎯 Что чинит этот фикс

1. **Нативный IMU-драйвер правого контроллера:**
   * **Причина:** апстримный InputPlumber поддерживал только внутренний «планшетный» IMU через Linux IIO/AMD SFH. Датчик съёмного правого Joy-Con оставался тёмным из-за проприетарного HID-протокола Lenovo.
   * **Фикс:** нативная HID-обработка в `go1_driver.rs` и `go2_driver.rs`: связь через `hidraw` на Interface 2, рукопожатие 7-байтными командами (`0x6A 0x02` / `0x07`) для разблокировки потока 16-битных данных движения с MCU контроллера.
2. **Мёртвый гироскоп в Steam Input (отсутствие вектора гравитации):**
   * **Причина:** стоковый конфиг InputPlumber не содержал `accel_3d`, эмуляция Steam Deck (`deck-uhid`) отдавала гравитацию `(0, 0, 0)`. Steam требует вектор 1G для компенсации дрейфа и ориентации — без него IMU полностью игнорируется.
   * **Фикс:** добавлен `accel_3d` с корректной матрицей ориентации и циклическими keep-alive отправками гравитации каждые 120 мс.
3. **Hotplug и отсоединение (восстановление после сброса MCU):**
   * **Причина:** док/отсоединение контроллера вызывает сброс питания MCU (`0x61eb` <-> `0x61ed`), обрывая поток движения и ломая циклы опроса `hidraw`.
   * **Фикс:** обработка переподключения повторяет 7-байтное рукопожатие и аккуратно перебиндивает поток без падения демона.
4. **Фильтр глитчей прошивки и линейная калибровка:**
   * **Причина:** прошивка Lenovo периодически шлёт ложные пакеты `0x00FE` / `0x00FF`, вызывая микрофризы и дёрганье камеры; завышенные множители вызывали клиппинг 16 бит в Steam.
   * **Фикс:** побайтовый фильтр невалидных пакетов и нормализованное масштабирование 1:1 под физическую угловую скорость — нативные ползунки Steam Input работают как надо.
5. **Постоянный MAC DualSense (профили гироскопа переживают перезагрузку):**
   * **Причина:** апстрим генерировал случайный Bluetooth MAC при каждом создании виртуального устройства; Steam считал каждое подключение новым геймпадом и сбрасывал гироскоп и раскладки.
   * **Фикс:** фиксированные MAC-адреса (`e8:47:3a:d6:e7:74` для Normal, `e8:47:3a:d6:e7:ee` для Edge). Steam навсегда запоминает калибровки и раскладки.
6. **Динамическое переключение источника гироскопа (планшет / правый контроллер):**
   * Фича: мгновенное переключение между внутренним IMU планшета (`Source::Center`) и правым Joy-Con (`Source::Right`) без перезапуска игр и InputPlumber — через опрос файла `/etc/inputplumber/gyro_source`.
7. **Профилактика лагов тачпада/мыши:**
   * **Причина:** включение MCU IMU bypass (`0x03`) отключает аппаратную фильтрацию оптического тачпада в прошивке контроллера — курсор прыгает и дёргается.
   * **Фикс:** драйвер принудительно держит `bypass=0x00` — тачпад плавный, поток IMU при этом активен.
8. **Анти-джиттер фильтр и непрерывная мягкая мёртвая зона:**
   * **Причина:** жёсткий порог мёртвой зоны создаёт скачок 0 ↔ 24 LSB и нервный микро-статтер при точном прицеливании; шум MEMS 350 Гц вызывает дрожание.
   * **Фикс:** непрерывная мягкая мёртвая зона (`18.0 LSB`) — движение начинается плавно с 1 LSB; адаптивный EMA-фильтр низких частот ($\alpha = 0.35$ для микро-прицеливания, $\alpha = 0.95$ для быстрых фликов) с нулевой ощутимой задержкой.
9. **Автокалибровка нулевого смещения в полёте (устранение дрейфа):**
   * **Причина:** температурные изменения и допуски крепления Joy-Con вызывают постоянные смещения и самопроизвольный дрейф камеры.
   * **Фикс:** драйвер следит за дисперсией дельт по всем трём осям; когда контроллер неподвижен $\ge 0.6$ секунды, непрерывно обучает нулевые офсеты и вычитает их в реальном времени. 100% симметрия направлений, дрейф устранён полностью.

### 📁 Состав репозитория

| Файл | Описание |
| :--- | :--- |
| `install-steamos.sh` / `uninstall-steamos.sh` | **Установщик/откат для SteamOS 3.9.x без отключения неизменяемости rootfs** |
| `BUILD.md` | Воспроизводимая сборка пропатченного бинарника (коммит апстрима + тулчейн) |
| `SHA256SUMS` | Контрольная сумма бинарника |
| `publish-release.sh` | Создание релиза и загрузка zip-архива как ассета |
| `fix-inputplumber.sh` | Универсальный инструмент сборки и обслуживания (установка, пересборка из исходников, pacman-хук, удаление, диагностика) |
| `uninstall-gyro-fix.sh` | Полное удаление: возврат стокового бинарника, очистка udev/yaml-оверрайдов, сброс MCU |
| `set-controller-gyro-speed.sh` | Регулятор множителя скорости гироскопа правого Joy-Con в реальном времени (`/etc/inputplumber/controller_gyro_speed`) |
| `set-gyro-source.sh` | Переключение источника гироскопа между планшетом и контроллером на лету |
| `set-ds5-gyro-speed.sh` | Регулятор множителя гироскопа для эмуляции DualSense |
| `inputplumber-legiongo.patch` | Чистый git-патч против апстрима InputPlumber (`ShadowBlip/InputPlumber`) |
| `50-legion_go.yaml` | Исправленный профиль устройства (`deck-uhid` по умолчанию) |
| `99-inputplumber-device-setup.rules` | Udev-правила для прав `hidraw` и устранения лагов мыши |
| `test-gyro.py` | Диагностика Pitch, Yaw, Roll и 1G Accel в реальном времени |
| `test-dualsense-gyro.py` | Диагностика IMU DualSense |
| `set-gyro-sensitivity.sh` | Регулировка чувствительности планшетного гироскопа в конфиге |
| `fix-mouse-lag.sh` | Сброс оптического сенсора тачпада и bypass-настроек MCU |
| `INPUTPLUMBER_GYRO_FIX.md` | Подробная техническая документация по архитектуре и протоколу |
| `INPUTPLUMBER_PR612_FEEDBACK.md` | Отчёт о валидации и шаблоны фидбека для PR #612 |

### 🚀 Быстрый старт (SteamOS 3.9.x)

```bash
# 1. Распакуйте архив из Releases и перейдите в папку
# 2. Установка
bash install-steamos.sh

# 3. Проверка гироскопа
python3 ~/legion-go-gyro-fix/test-gyro.py

# 4. В Steam: Настройки → Контроллер → Калибровка гироскопа — должны быть оси
```

В игре: Параметры контроллера → Гироскоп → поведение **«Как мышь»**, ориентация **«Player Space»**, кнопка включения — **«Касание правого стика»** (задняя кнопка M2 зашита в драйвере под RightStickTouch).

### 🧹 Полный откат (SteamOS)

```bash
bash ~/legion-go-gyro-fix/uninstall-steamos.sh
```

Убирает override сервиса, конфиг, udev-правила и файлы фикса, возвращает штатный inputplumber.

### 🎮 Настройка гироскопа в игре (Steam Input)

1. Откройте игру, зажмите **Steam / Legion-L** → Параметры контроллера → **Изменить раскладку** → **Гироскоп**.
2. Поведение: **«Как мышь»** (для шутеров) или **«Как правый стик»**.
3. Ориентация: **«Player Space»** (динамически объединяет Yaw и Roll — естественный прицел в любой позе).
4. Кнопка включения: **«Касание правого стика»** (M2), **«Мягкое нажатие ЛТ»** (ADS) или **«Всегда включён»**.
5. Проверка горизонта: Настройки Steam → Контроллер → Калибровка → Гироскоп.

---

## 🇬🇧 English version

Complete solution, native HID driver patch, configuration profiles, and auto-repair scripts to enable fully functional, smooth 200 Hz gyroscope and motion aiming on the **Lenovo Legion Go** using **InputPlumber**, with persistent **DualSense (DS5)** and **Steam Deck (`deck-uhid`)** support.

Includes a native reverse-engineered HID driver to read the **detachable Right Controller IMU** directly via `hidraw`, bypassing tablet-only limitations.

Works seamlessly in both **Desktop Mode** and **Gamescope (Steam Game Mode)** on Arch Linux, CachyOS, Bazzite, ChimeraOS, other Linux distributions, and **Valve SteamOS 3.9.x**.

> ### 🍃 SteamOS 3.9.x users (Legion Go + Valve SteamOS)
>
> This fork adds a **SteamOS-specific installer that does not require
> `steamos-readonly disable`**: the patched binary lives in `~/legion-go-gyro-fix/`
> and the stock `inputplumber.service` is redirected to it via a systemd override.
> The system partition is never touched, and OS updates cannot revert the fix.
>
> ```bash
> bash install-steamos.sh      # install (config, udev rules, service override)
> python3 ~/legion-go-gyro-fix/test-gyro.py   # verify Pitch/Yaw/Roll live
> bash ~/legion-go-gyro-fix/uninstall-steamos.sh   # full rollback
> ```
>
> A ready-made archive for SteamOS is attached to [GitHub Releases](https://github.com/WAYK-A/inputplumber-legion-go-fix/releases). See [BUILD.md](BUILD.md) for the reproducible build of the prebuilt binary and [SHA256SUMS](SHA256SUMS) for integrity checks. Root cause and upstream status:
> [ShadowBlip/InputPlumber#678](https://github.com/ShadowBlip/InputPlumber/issues/678),
> [ValveSoftware/SteamOS#2440](https://github.com/ValveSoftware/SteamOS/issues/2440).

### 🎯 What This Fix Solves

1. **Native Right-Controller IMU Driver:**
   * **Cause:** Upstream InputPlumber only supported the internal tablet IMU via Linux IIO/AMD SFH. The detachable right Joy-Con sensor remained dark due to Lenovo's proprietary HID protocol.
   * **Fix:** Implemented native HID handling in `go1_driver.rs` and `go2_driver.rs`. It communicates via `hidraw` on Interface 2, sending raw 7-byte initialization handshakes (`0x6A 0x02` / `0x07`) to unlock high-rate 16-bit motion streaming from the controller MCU.
2. **Dead/Disabled Gyro in Steam Input (Missing Gravitational Vector):**
   * **Cause:** Stock InputPlumber configuration omitted `accel_3d`. Steam Deck emulation (`deck-uhid`) reported `(0, 0, 0)` for gravity. Steam requires a 1G gravitational vector to calculate drift compensation and orientation; without it, Steam completely ignores the IMU.
   * **Fix:** Added `accel_3d` with proper orientation mapping and cyclical 120 ms keep-alive gravity broadcasts.
3. **Hotplug & Detach Resilience (MCU Reset Recovery):**
   * **Cause:** Docking or undocking the controller triggers an MCU power reset (`0x61eb` <-> `0x61ed`), dropping motion streaming and breaking `hidraw` polling loops.
   * **Fix:** Reconnect handling detects controller state changes, re-executes the unpadded 7-byte wake-up handshake, and cleanly rebinds the polling thread without crashing the daemon.
4. **Firmware Glitch Filter & Linear Calibration:**
   * **Cause:** Lenovo's firmware intermittently transmits spurious `0x00FE` / `0x00FF` gyro packets, causing micro-stutters and sudden view snaps. Furthermore, excessive artificial multipliers caused immediate 16-bit clipping in Steam.
   * **Fix:** Implemented an exact byte glitch filter (dropping invalid packets) and normalized scaling to a clean 1:1 ratio matching the physical controller angular velocity, allowing native Steam Input sliders to function properly.
5. **DualSense MAC Persistence (Lost Gyro Profiles on Reboot):**
   * **Cause:** Upstream `src/input/target/dualsense.rs` generated a random Bluetooth MAC address on every virtual device creation. Steam treated every reconnection as a brand new controller, resetting Gyro to "Disabled" and wiping layouts.
   * **Fix:** Hardcoded persistent MAC addresses (`e8:47:3a:d6:e7:74` for Normal, `e8:47:3a:d6:e7:ee` for Edge). Steam permanently remembers calibrations and per-game mappings.
6. **Dynamic Gyro Source Switching (Tablet vs. Detached Right Controller):**
   * **Feature:** Allows seamlessly switching between the internal Tablet IMU (`Source::Center`) and the Right Joy-Con Controller IMU (`Source::Right`, for detached/docked play) on-the-fly without restarting games or InputPlumber.
   * **Fix:** Added live polling of `/etc/inputplumber/gyro_source`.
7. **Touchpad / Mouse Lag Prevention:**
   * **Cause:** Enabling MCU IMU bypass (`0x03`) turns off internal hardware filtering on the optical trackpad in the controller firmware, causing cursor jumping and stutter.
   * **Fix:** Driver logic enforces `bypass=0x00`, keeping the optical sensor smooth while IMU streaming remains fully active.
8. **Anti-Jitter Filtering & Continuous Soft Deadzone:**
   * **Cause:** Standard hard-threshold deadzones create an abrupt 0 ↔ 24 LSB jump cliff, causing nervous micro-stutter during fine sniper aiming. Raw 350 Hz MEMS noise also causes trembling.
   * **Fix:** Replaced hard threshold with a continuous soft-deadzone (`18.0 LSB`), ensuring motion starts smoothly at 1 LSB without threshold popping. Integrated an adaptive EMA low-pass filter ($\alpha = 0.35$ for micro-aiming, $\alpha = 0.95$ for rapid flicks) with 0 ms perceptible latency.
9. **In-Flight Zero-Rate Auto-Bias Calibration (Drift Elimination):**
   * **Cause:** Environmental temperature changes and Joy-Con mounting tolerances induce DC offsets, causing subtle uncommanded camera drift.
   * **Fix:** Driver monitors delta variance across all 3 gyro axes. When the controller rests stationary for $\ge 0.6$ seconds, it continuously learns and converges hardware zero-offsets, subtracting them in real-time. This guarantees 100% directional symmetry and eliminates drift completely.

### 📁 Repository Contents

| File | Description |
| :--- | :--- |
| `install-steamos.sh` / `uninstall-steamos.sh` | **SteamOS 3.9.x installer/rollback without disabling rootfs immutability** |
| `BUILD.md` | Reproducible build instructions for the prebuilt binary (upstream commit + toolchain) |
| `SHA256SUMS` | Integrity checksum for the prebuilt binary |
| `publish-release.sh` | Creates a Release and uploads the zip archive as its asset |
| `fix-inputplumber.sh` | Comprehensive build & maintenance tool (installer, source rebuild, pacman hook, uninstaller, health check) |
| `uninstall-gyro-fix.sh` | Complete uninstaller: restores stock binary, cleans udev/yaml overrides, resets MCU to defaults |
| `set-controller-gyro-speed.sh` | Live real-time speed multiplier tuner for Right Joy-Con gyro (`/etc/inputplumber/controller_gyro_speed`) |
| `set-gyro-source.sh` | Helper script to switch active gyro source between tablet and controller on-the-fly |
| `set-ds5-gyro-speed.sh` | Dynamic real-time speed multiplier adjuster for DualSense gyro emulation |
| `inputplumber-legiongo.patch` | Clean, standalone Git patch against upstream InputPlumber (`ShadowBlip/InputPlumber`) |
| `50-legion_go.yaml` | Corrected InputPlumber device configuration profile (`deck-uhid` default) |
| `99-inputplumber-device-setup.rules` | Udev rules to ensure permissions for `hidraw` controller nodes and eliminate mouse lag |
| `test-gyro.py` | Real-time terminal diagnostic tool verifying Pitch, Yaw, Roll, and 1G Accel |
| `test-dualsense-gyro.py` | Real-time terminal diagnostic tool for DualSense IMU data |
| `set-gyro-sensitivity.sh` | Adjust tablet gyro sensitivity multiplier directly in device configuration |
| `fix-mouse-lag.sh` | Reset touchpad optical sensor and controller MCU bypass settings |
| `INPUTPLUMBER_GYRO_FIX.md` | In-depth technical architecture and protocol documentation |
| `INPUTPLUMBER_PR612_FEEDBACK.md` | Validation report and upstream feedback templates for PR #612 |

### 🚀 Quick Start (SteamOS 3.9.x)

```bash
# 1. Download and unzip the archive from Releases
# 2. Install
bash install-steamos.sh

# 3. Verify the gyroscope
python3 ~/legion-go-gyro-fix/test-gyro.py

# 4. In Steam: Settings -> Controller -> Gyro Calibration (axes should be present)
```

In-game: Controller Settings -> Gyro -> behavior **"As Mouse"**, orientation **"Player Space"**, enable button **"Right Stick Touch"** (the rear M2 button is hardwired to RightStickTouch in the driver).

For Arch-based distributions, the original flow applies:
```bash
sudo bash ~/fix-inputplumber.sh
```

### 🧹 Complete Uninstall & Factory Reset (SteamOS)

```bash
bash ~/legion-go-gyro-fix/uninstall-steamos.sh
```

Removes the service override, config, udev rules and fix files, and restarts the stock inputplumber. The 8-step factory reset protocol of the original Arch uninstaller (`uninstall-gyro-fix.sh`) — stop daemon, remove pacman hooks, restore stock binary, remove config overrides, reset udev rules, reset controller MCU/sysfs, clean systemd overrides, verify package integrity — is described in that script and documented in `INPUTPLUMBER_GYRO_FIX.md`.

### 🎮 In-Game Gyro Setup (Steam Input)

1. Open Steam (Desktop Mode or Gamescope Game Mode).
2. Open your game, press **Steam button / Legion-L** $\rightarrow$ Controller Settings $\rightarrow$ **Edit Layout** $\rightarrow$ **Gyro**.
3. Set **Gyro Behavior** to:
   * **As Mouse** *(Recommended for FPS and precise aiming)*
   * **As Right Joystick** *(For games without simultaneous mouse + gamepad support)*
4. Set **Gyro Orientation** to:
   * **"Player Space"** *(Recommended: dynamically fuses Yaw and Roll based on your handheld viewing angle for natural aiming in any posture).*
5. Set **Gyro Enable Button**:
   * **"Right Stick Touch"** *(The upper rear M2 button is hardwired to RightStickTouch in our driver – resting your finger on M2 engages gyro instantly without always-on twitching!)*
   * **"Left Trigger Soft Pull"** *(Engages gyro when aiming down sights / ADS).*
   * **"Always On"**.
6. In **Steam Settings $\rightarrow$ Controller $\rightarrow$ Calibration $\rightarrow$ Gyroscope**, verify that the horizon is level and responsive.

---

## 👥 Участники / Contributors

* **[@WAYK-A](https://github.com/WAYK-A)** — диагностика на живом железе (SteamOS 3.9.5, Legion Go 8APU1), SteamOS-адаптация установщика без отключения rootfs, тестирование фикса в играх / live-hardware diagnostics, SteamOS installer adaptation, in-game testing.
* **Kimi (Moonshot AI)** — исследование апстрима и готовых кейсов (InputPlumber#678, SteamOS#2440), сборка пропатченного бинарника из ShadowBlip/InputPlumber@`7b69754`, подготовка репозитория, релизов и документации / upstream research, building the patched binary, repository, releases and documentation.

Первоначальный патч и архивные скрипты — [QQCry](https://github.com/QQCry/inputplumber-legion-go-fix) (MIT). / Original patch and base scripts by [QQCry](https://github.com/QQCry/inputplumber-legion-go-fix) (MIT).

---

## 📜 Лицензия / License
MIT License
