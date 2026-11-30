# System Utilities

# Reload shell configuration
alias reload="source ~/.zshrc"
alias openspec-watch="watch -c \"FORCE_COLOR=3 openspec view\""
# Edit system files (if needed - uncomment)
# alias hosts="sudo vim /etc/hosts"
# alias vhosts="vi /Applications/XAMPP/etc/extra/httpd-vhosts.conf"

# Revive mouse scroll when Logi Options+ goes unresponsive.
# Options+ intercepts scroll through a CGEventTap; under heavy CPU load macOS
# disables the tap on timeout and the agent never re-registers it — the cursor
# keeps moving but scroll dies. launchd relaunches the agent automatically.
alias fixscroll="killall logioptionsplus_agent"
