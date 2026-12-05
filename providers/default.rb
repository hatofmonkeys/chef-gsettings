require 'etc'

# Coerces the ruby type into a string that can
# be passed to gsettings via the command line
def format_value_for_commandline(v)
  if v.kind_of?(String)
    # It's a hard coded string value, user already did the
    # formatting so pass it along to the command
    return "'#{v}'"
  elsif v.kind_of?(Array)
    return '"[\'' + v.join("', '") + '\']"'
  else
    v = v.to_s
    return "'#{v}'"
  end
end

# Get the current value for the specified setting
def get_current_gsetting_value(user, schema, option)
  output = `sudo -u #{user} gsettings get #{schema} #{option}`
  return output.strip()
end

# Wrap the gsettings command so it has:
#   - HOME pointing at the target user's home (so dconf writes to
#     the right $HOME/.cache/dconf/user, not root's).
#   - A D-Bus session bus (dbus-run-session), so dconf-service has
#     somewhere to commit writes without an X11/Wayland session.
#     Without this, chef-solo running as root produces:
#       failed to commit changes to dconf: Cannot autolaunch D-Bus
#       without X11 $DISPLAY
# dbus-run-session is in the `dbus` package on every Ubuntu/Debian
# where dconf runs, so no extra install step is needed.
def wrap_for_user(gsettings_cmd)
  "dbus-run-session -- #{gsettings_cmd}"
end

action :set do
  value = format_value_for_commandline(new_resource.value)
  cmd = "gsettings set #{new_resource.schema} #{new_resource.option} #{value}"
  current_value = get_current_gsetting_value(new_resource.user, new_resource.schema, new_resource.option)
  if current_value != value then
    msg = "Updating gsetting config #{new_resource.schema} #{new_resource.option} "
    msg += "from #{current_value} to #{value}"
    execute msg do
      command wrap_for_user(cmd)
      user new_resource.user
      environment 'HOME' => Etc.getpwnam(new_resource.user).dir
    end
  end
end

action :reset do
  if new_resource.recursive then
    cmd = "gsettings reset-recursively #{new_resource.schema}"
    cmd_name = "Recursively unsetting gsettings key '#{new_resource.schema}'"
  else
    schema = new_resource.schema
    key = new_resource.option
    cmd = "gsettings reset #{schema} #{key}"
    cmd_mame = "Unsetting gsettings key '#{key}'"
  end
  execute cmd_name do
    command wrap_for_user(cmd)
    user new_resource.user
    environment 'HOME' => Etc.getpwnam(new_resource.user).dir
  end
end
