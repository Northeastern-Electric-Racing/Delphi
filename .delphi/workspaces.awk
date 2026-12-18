# Parse workspace.yml for setup and CI. Emit "link <name> <depth>" or "error <message>".
# A mapping needs exactly one depth field indented beyond its key, even across comments.
function flush() {
  if (pending == "") return
  if (!depth) print "error missing depth for workspace: " pending
  else print "link", pending, depth
  pending = depth = ""
}
/^[[:space:]]*(#|$)/ { next }
{
  sub(/[[:space:]]*#.*$/, "")
  sub(/[[:space:]]+$/, "")
  if (pending != "" && /^ +depth:/) {
    if (depth || match($0, /[^ ]/) <= column || $0 !~ /^ +depth: +[1-9][0-9]*$/) {
      print "error bad workspace depth for " pending " (want one indented positive integer): " $0
      pending = depth = ""
    } else depth = $2
    next
  }
  flush()
}
/^[^[:space:]]/ { links = ($0 == "workspaces:"); next }
links {
  column = match($0, /[^ -]/)
  if ($0 !~ /^ +- +[a-z0-9][a-z0-9-]*(\.[a-z0-9][a-z0-9-]*)*:?$/) {
    sub(/^[[:space:]]*-[[:space:]]+/, "")
    print "error bad workspaces entry: " $0
    next
  }
  name = $2
  mapped = sub(/:$/, "", name)
  if (seen[name]++) { print "error duplicate workspace: " name; next }
  if (mapped) pending = name
  else print "link", name, 1
}
END { flush() }
