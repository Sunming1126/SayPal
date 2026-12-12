"""Transfer the local SayPal voice credential to one Android debug emulator."""

import argparse
import json
import subprocess
from pathlib import Path

PACKAGE = 'com.caoyuming.saypal'
DEFAULT_CONFIG = Path(__file__).resolve().parents[1] / '.local' / 'saypal-online.json'
VOICE_URL = 'https://onesay.top/saypal/voice'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('serial', help='ADB emulator serial, such as emulator-5558')
    parser.add_argument('--config', type=Path, default=DEFAULT_CONFIG)
    args = parser.parse_args()
    if not args.serial.startswith('emulator-'):
        parser.error('Choose a local Android emulator.')

    try:
        config = json.loads(args.config.read_text(encoding='utf-8-sig'))
        token = config['SAYPAL_CHAT_TOKEN'].strip()
        url = config['SAYPAL_API_BASE_URL'].rstrip('/')
    except (AttributeError, KeyError, OSError, ValueError):
        parser.error('No valid local SayPal voice configuration was found.')
    if url != VOICE_URL or not 0 < len(token.encode()) <= 4096:
        parser.error('The configuration must target the default SayPal voice service.')

    device = ['adb', '-s', args.serial]
    probe = subprocess.run(
        [*device, 'shell', 'run-as', PACKAGE, 'test', '-d', 'files'],
        capture_output=True,
        timeout=15,
    )
    if probe.returncode != 0:
        parser.error('Install and start the Android debug build once before provisioning.')

    command = (
        "run-as " + PACKAGE + " sh -c 'umask 077; "
        "cat >files/saypal.debug.voice-token.new && "
        "mv -f files/saypal.debug.voice-token.new files/saypal.debug.voice-token'"
    )
    result = subprocess.run(
        [*device, 'shell', '-T', command],
        input=token.encode(),
        capture_output=True,
        timeout=15,
    )
    if result.returncode != 0:
        parser.error('Could not write the emulator’s private debug credential inbox.')
    print('Credential delivered. The debug app imports it on the next launch.')


if __name__ == '__main__':
    main()
