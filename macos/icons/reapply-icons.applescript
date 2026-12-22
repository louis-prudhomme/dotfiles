-- Source of "Reapply Icons.app", built by `./setup.sh icons`. The launch agent
-- starts this app rather than the script, so that macOS's App Management
-- permission (needed to change other apps' icons) is granted to this app alone.
-- It runs reapply-icons.bash from its own folder and appends to the log.
-- Errors are logged by the script; `try` keeps the app from showing a dialog.
try
	do shell script "cd \"$(dirname " & quoted form of POSIX path of (path to me) & ")\" && ./reapply-icons.bash >>\"$HOME/Library/Logs/reapply-icons.log\" 2>&1"
end try
