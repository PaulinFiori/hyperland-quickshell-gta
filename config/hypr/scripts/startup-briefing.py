#!/usr/bin/env python3
# ============================================================
# STARTUP BRIEFING & MODAL - VICE CITY // LEONIDA OS (GTA VI)
# Dispara notificação no Quickshell e/ou abre modal centralizado
# com Clima, Notícia Tech do Momento e Diretriz do Dia.
# ============================================================

import os
import sys
import time
import random
import urllib.request
import xml.etree.ElementTree as ET
import subprocess

VICE_QUOTES = [
    "\"O futuro já está aqui, apenas não está uniformemente distribuído.\" — William Gibson",
    "\"A melhor maneira de prever o futuro é inventá-lo.\" — Alan Kay",
    "\"Qualquer tecnologia suficientemente avançada é indistinguível de magia.\" — Arthur C. Clarke",
    "\"Computadores são como bicicletas para nossas mentes.\" — Steve Jobs",
    "\"A tecnologia só tem sentido quando amplia o potencial humano.\" — Linus Torvalds",
    "\"Bem-vindo a Vice City: foco, código limpo e zero bugs hoje.\" — Leonida OS",
    "\"Grandes sistemas nascem de pequenos commits bem feitos.\" — Dev Manifesto",
    "\"Mantenha a calma, o café quente e o terminal aberto.\" — Vice Beach Terminal"
]

def fetch_weather():
    """Obtém clima atual da cidade com timeout curto para não travar"""
    try:
        req = urllib.request.Request(
            "http://wttr.in/?format=%c+%t+(%l)",
            headers={"User-Agent": "curl/7.88.1"}
        )
        with urllib.request.urlopen(req, timeout=2.5) as resp:
            raw = resp.read().decode('utf-8', errors='ignore').strip()
            cleaned = " ".join(raw.split())
            if cleaned and not cleaned.startswith("<") and "Unknown" not in cleaned:
                return cleaned
    except Exception:
        pass
    return None

def fetch_tech_news():
    """Busca a última manchete de tecnologia via feed RSS em tempo real"""
    feeds = [
        "https://olhardigital.com.br/feed/",
        "https://g1.globo.com/rss/g1/tecnologia/",
        "https://tecnoblog.net/feed/"
    ]
    for url in feeds:
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64)"})
            with urllib.request.urlopen(req, timeout=2.5) as resp:
                content = resp.read()
                root = ET.fromstring(content)
                items = root.findall(".//item")
                if items:
                    title_elem = items[0].find("title")
                    if title_elem is not None and title_elem.text:
                        title = title_elem.text.strip()
                        if len(title) > 85:
                            title = title[:82] + "..."
                        return title
        except Exception:
            continue
    return None

def show_modal(weather, news, quote, auto_close_sec=None):
    """Exibe modal central GTK4 estilo GTA VI / Vice City com o briefing completo"""
    import gi
    gi.require_version('Gtk', '4.0')
    gi.require_version('Gdk', '4.0')
    from gi.repository import Gtk, Gdk, GLib, Gio

    class ViceModal(Gtk.Application):
        def __init__(self):
            super().__init__(application_id="com.vicecity.briefing.modal", flags=Gio.ApplicationFlags.NON_UNIQUE)

        def do_activate(self):
            win = Gtk.ApplicationWindow(application=self, title="cyber-briefing-modal")
            win.set_default_size(680, 415)
            win.set_decorated(False)
            win.set_resizable(False)

            css = """
            window {
                background-color: transparent;
            }
            .modal-card {
                background-color: rgba(12, 7, 22, 0.96);
                border: 2px solid #ff2e97;
                border-radius: 20px;
                padding: 26px 34px;
                box-shadow: 0 0 36px rgba(255, 46, 151, 0.35), 0 0 18px rgba(0, 245, 255, 0.2);
            }
            .title-brand {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 22px;
                font-weight: 800;
                font-style: italic;
            }
            .title-sub {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 11px;
                font-weight: 600;
                color: #c4b5fd;
                letter-spacing: 2.2px;
                margin-bottom: 12px;
            }
            .avatar-frame {
                border-radius: 999px;
                border: 2px solid #00f5ff;
                background-color: #160e26;
            }
            .info-panel {
                background-color: rgba(22, 14, 38, 0.85);
                border: 1px solid rgba(0, 245, 255, 0.25);
                border-radius: 12px;
                padding: 10px 14px;
                margin-bottom: 10px;
            }
            .info-label {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 13px;
                font-weight: 700;
                color: #00f5ff;
            }
            .info-text {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 13px;
                color: #f8fafc;
            }
            .quote-panel {
                background-color: rgba(255, 46, 151, 0.10);
                border-left: 3.5px solid #ff2e97;
                border-radius: 8px;
                padding: 14px 18px;
                margin-top: 6px;
                margin-bottom: 14px;
            }
            .quote-label {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 12px;
                font-weight: 700;
                color: #ffd166;
            }
            .quote-text {
                font-family: 'JetBrainsMono Nerd Font', sans-serif;
                font-size: 14px;
                font-style: italic;
                font-weight: 500;
                color: #fce7f3;
            }
            .footer-hint {
                font-family: 'JetBrainsMono Nerd Font', monospace;
                font-size: 11px;
                color: #7c6fa0;
            }
            """
            provider = Gtk.CssProvider()
            provider.load_from_data(css.encode('utf-8'))
            Gtk.StyleContext.add_provider_for_display(
                Gdk.Display.get_default(),
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            )

            card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            card.add_css_class('modal-card')

            # Top Header (Avatar Vice City + Títulos)
            header_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=16)
            header_box.set_halign(Gtk.Align.CENTER)
            header_box.set_margin_bottom(8)

            avatar_path = os.path.expanduser('~/.config/quickshell/assets/vice-avatar.png')
            if os.path.exists(avatar_path):
                pic = Gtk.Picture.new_for_filename(avatar_path)
                pic.set_size_request(56, 56)
                pic.set_can_shrink(True)
                pic.set_content_fit(Gtk.ContentFit.COVER)
                pic.add_css_class('avatar-frame')
                header_box.append(pic)

            title_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            title_box.set_valign(Gtk.Align.CENTER)
            lbl_title = Gtk.Label()
            lbl_title.set_markup("<i><span foreground='#ffd166'>★</span> <span foreground='#ff2e97'>VICE</span> <span foreground='#00f5ff'>CITY</span> <span foreground='#ffffff'>// LEONIDA OS</span></i>")
            lbl_title.add_css_class('title-brand')
            lbl_title.set_halign(Gtk.Align.START)
            title_box.append(lbl_title)

            lbl_sub = Gtk.Label(label="MIAMI NEON • BRIEFING DIÁRIO")
            lbl_sub.add_css_class('title-sub')
            lbl_sub.set_halign(Gtk.Align.START)
            title_box.append(lbl_sub)

            header_box.append(title_box)
            card.append(header_box)

            # Painel 1: Clima
            p_weather = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            p_weather.add_css_class('info-panel')
            w_icon = Gtk.Label(label="🌡️ CLIMA:")
            w_icon.add_css_class('info-label')
            w_val = Gtk.Label(label=weather if weather else "Telemetria local conectada")
            w_val.add_css_class('info-text')
            w_val.set_wrap(True)
            p_weather.append(w_icon)
            p_weather.append(w_val)
            card.append(p_weather)

            # Painel 2: Notícia Tech
            if news:
                p_news = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
                p_news.add_css_class('info-panel')
                n_icon = Gtk.Label(label="⚡ TECH NEWS:")
                n_icon.add_css_class('info-label')
                n_val = Gtk.Label(label=news)
                n_val.add_css_class('info-text')
                n_val.set_wrap(True)
                p_news.append(n_icon)
                p_news.append(n_val)
                card.append(p_news)

            # Painel 3: Diretriz do Dia
            p_quote = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            p_quote.add_css_class('quote-panel')
            q_title = Gtk.Label(label="★ DIRETRIZ DO DIA:")
            q_title.add_css_class('quote-label')
            q_title.set_halign(Gtk.Align.START)
            p_quote.append(q_title)

            q_text = Gtk.Label(label=quote)
            q_text.add_css_class('quote-text')
            q_text.set_wrap(True)
            q_text.set_halign(Gtk.Align.START)
            p_quote.append(q_text)
            card.append(p_quote)

            # Footer
            lbl_footer = Gtk.Label(label="[ Pressione ESC ou clique na janela para fechar ]")
            lbl_footer.add_css_class('footer-hint')
            lbl_footer.set_halign(Gtk.Align.CENTER)
            card.append(lbl_footer)

            win.set_child(card)

            key_controller = Gtk.EventControllerKey()
            def on_key(ctrl, keyval, keycode, state):
                if keyval in (Gdk.KEY_Escape, Gdk.KEY_Return, Gdk.KEY_space, Gdk.KEY_q):
                    self.quit()
                    return True
                return False
            key_controller.connect("key-pressed", on_key)
            win.add_controller(key_controller)

            click_controller = Gtk.GestureClick()
            click_controller.connect("released", lambda g, n, x, y: self.quit())
            win.add_controller(click_controller)

            if auto_close_sec:
                GLib.timeout_add_seconds(auto_close_sec, lambda: self.quit())

            win.present()

    app = ViceModal()
    app.run([])

def send_notification(weather, news, quote):
    """Envia notificação limpa para o servidor nativo do Quickshell"""
    body_parts = []
    if weather:
        body_parts.append(f"🌡️ Clima: {weather}")
    else:
        body_parts.append("🌴 Telemetria: Sensores locais conectados")

    if news:
        body_parts.append(f"⚡ Tech News: {news}")

    body_parts.append(f"★ {quote}")
    body = "\n".join(body_parts)

    avatar_path = os.path.expanduser('~/.config/quickshell/assets/vice-avatar.png')
    cmd = [
        'notify-send',
        '-a', 'VICE CITY',
        '-u', 'normal',
        '-t', '7500',
    ]
    if os.path.exists(avatar_path):
        cmd.extend(['-i', avatar_path])
    cmd.extend(['🌴 VICE CITY // SISTEMA INICIALIZADO', body])

    try:
        subprocess.run(cmd, check=True)
    except Exception as e:
        sys.stderr.write(f"Erro ao disparar briefing de inicialização: {e}\n")

def main():
    mode = "notify"
    if len(sys.argv) > 1:
        if sys.argv[1] == "--modal":
            mode = "modal"
        elif sys.argv[1] == "--splash":
            mode = "splash"

    # No boot, aguarda o Quickshell registrar org.freedesktop.Notifications (evita acordar Mako)
    if mode in ("notify", "splash"):
        time.sleep(2.5)

    weather = fetch_weather()
    news = fetch_tech_news()
    quote = random.choice(VICE_QUOTES)

    if mode == "modal":
        show_modal(weather, news, quote, auto_close_sec=None)
    elif mode == "splash":
        send_notification(weather, news, quote)
        show_modal(weather, news, quote, auto_close_sec=7)
    else:
        send_notification(weather, news, quote)

if __name__ == '__main__':
    main()
