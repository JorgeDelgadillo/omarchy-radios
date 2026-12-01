#!/usr/bin/env python3
"""Inspect and toggle Wi-Fi / Bluetooth adapters via sysfs and rfkill."""

import glob
import json
import os
import subprocess
import sys


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return ""


def find_usb_parent(real_dev_path):
    """Walk up from a sysfs device path to find the enclosing USB device dir."""
    cur = real_dev_path
    while cur and cur != "/":
        if os.path.exists(os.path.join(cur, "idVendor")) and os.path.exists(
            os.path.join(cur, "idProduct")
        ):
            return cur
        cur = os.path.dirname(cur)
    return None


def find_net_iface(real_dev_path):
    """For an ieee80211 phy device, find its wireless net interface name."""
    # real_dev_path is typically .../ieee80211/phyX
    net_dir = os.path.join(real_dev_path, "device", "net")
    if os.path.isdir(net_dir):
        entries = sorted(os.listdir(net_dir))
        if entries:
            return entries[0]
    parent_net = os.path.join(os.path.dirname(os.path.dirname(real_dev_path)), "net")
    if os.path.isdir(parent_net):
        entries = sorted(os.listdir(parent_net))
        if entries:
            return entries[0]
    return ""


def classify_adapter(rfkill_dir):
    rf_id = int(os.path.basename(rfkill_dir).replace("rfkill", ""))
    name = read_text(os.path.join(rfkill_dir, "name"))
    rf_type = read_text(os.path.join(rfkill_dir, "type"))
    soft = read_text(os.path.join(rfkill_dir, "soft")) == "1"
    hard = read_text(os.path.join(rfkill_dir, "hard")) == "1"

    dev_link = os.path.join(rfkill_dir, "device")
    real_dev = os.path.realpath(dev_link) if os.path.exists(dev_link) else ""

    usb_dir = find_usb_parent(real_dev) if real_dev else None
    source = "internal"
    label = name
    vid = ""
    pid = ""

    if usb_dir:
        vid = read_text(os.path.join(usb_dir, "idVendor")).lower()
        pid = read_text(os.path.join(usb_dir, "idProduct")).lower()
        product = read_text(os.path.join(usb_dir, "product"))
        manufacturer = read_text(os.path.join(usb_dir, "manufacturer"))

        # Intel (8087) internal M.2 combo cards expose Bluetooth over an internal USB port.
        if vid == "8087":
            source = "internal"
            label = "Intel Bluetooth" if not product else product
        else:
            source = "usb"
            parts = [p for p in (manufacturer, product) if p]
            if parts:
                # Avoid duplicating manufacturer if product already contains it.
                if len(parts) == 2 and parts[0].lower() in parts[1].lower():
                    label = parts[1]
                else:
                    label = " ".join(parts)
            else:
                label = f"USB {vid}:{pid}"
    else:
        source = "internal"
        # Try to read PCI driver name
        driver_link = os.path.join(real_dev, "device", "driver")
        if not os.path.exists(driver_link):
            driver_link = os.path.join(os.path.dirname(os.path.dirname(real_dev)), "driver")
        driver = os.path.basename(os.path.realpath(driver_link)) if os.path.exists(driver_link) else ""
        if driver == "iwlwifi":
            label = "Intel Wi-Fi"
        elif driver:
            label = driver

    iface = find_net_iface(real_dev) if rf_type == "wlan" and real_dev else name

    return {
        "id": rf_id,
        "name": name,
        "type": rf_type,
        "softBlocked": soft,
        "hardBlocked": hard,
        "enabled": (not soft) and (not hard),
        "source": source,
        "label": label,
        "iface": iface or name,
        "usbId": f"{vid}:{pid}" if vid and pid else "",
    }


def list_adapters():
    items = []
    for path in sorted(
        glob.glob("/sys/class/rfkill/rfkill*"),
        key=lambda p: int(os.path.basename(p).replace("rfkill", "")),
    ):
        try:
            item = classify_adapter(path)
            if item["type"] in ("bluetooth", "wlan"):
                items.append(item)
        except Exception:
            continue
    return items


def rfkill_cmd(action, rf_id):
    subprocess.run(
        ["rfkill", action, str(rf_id)],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "list"

    if cmd == "list":
        print(json.dumps({"adapters": list_adapters()}))
        return

    if cmd == "set" and len(args) >= 3:
        rf_id = int(args[1])
        enable = args[2].lower() in ("1", "true", "on", "unblock")
        rfkill_cmd("unblock" if enable else "block", rf_id)
        print(json.dumps({"adapters": list_adapters()}))
        return

    if cmd == "preset" and len(args) >= 2:
        mode = args[1].lower()
        adapters = list_adapters()
        for a in adapters:
            if mode == "usb":
                rfkill_cmd("unblock" if a["source"] == "usb" else "block", a["id"])
            elif mode == "internal":
                rfkill_cmd("unblock" if a["source"] == "internal" else "block", a["id"])
            elif mode == "all":
                rfkill_cmd("unblock", a["id"])
        print(json.dumps({"adapters": list_adapters()}))
        return

    sys.exit(1)


if __name__ == "__main__":
    main()
