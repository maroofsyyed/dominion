"""The OpenRouter key, from the macOS login Keychain (service "dominion-openrouter"). Never printed, logged
or written to a file. Store or rotate it with:
    security add-generic-password -U -a "$USER" -s dominion-openrouter -w   (prompts for the key)"""
import subprocess, sys

SERVICE = "dominion-openrouter"


def openrouter_key():
    k = subprocess.run(["security", "find-generic-password", "-s", SERVICE, "-w"],
                       capture_output=True, text=True).stdout.strip()
    if not k:
        sys.exit(f"No OpenRouter key in the Keychain (service {SERVICE}). See Tools/clipgen/secret.py.")
    return k
