# watcher
simple tool watching for file changes and overriding it's content

## Installation steps
1. update arguments in `watcher.plist` file and save it in `/Library/LaunchDaemons/com.user.watcher.plist`
2. run `install.zsh` script
3. verify by checking logs: `tail -f /var/log/watcher.log`

## Uninstallation
To stop and uninstall currently running service, run: `uninstall.zsh` script
