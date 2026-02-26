# watcher
simple tool watching for file changes and overriding it's content

## Installation steps
1. update arguments in `watcher.plist` file and save it in `/Library/LaunchDaemons/com.user.watcher.plist`
2. run `install.zsh` script
3. verify by checking logs: `tail -f /var/log/watcher.log`

## Uninstallation
To stop and uninstall currently running service, run: `uninstall.zsh` script

## Supported platforms
- MacOS
- Linux (no install script yet, but there is sample systemd.service you can use after building binary and installing it in /usr/local/bin)

*Windows is not supported / not tested. It may work for standard files, but for special purposes (like watching dns configuration changes) it won't work - Windows is keeping this configuration in registry and there are other networking mechanisms involved.*
