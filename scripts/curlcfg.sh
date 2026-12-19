# A value quoted for a curl config file (`curl -K`). Inside double quotes
# curl reads \\ \" \n \r \t \v as escapes, so a password holding a quote, a
# backslash or a line break stays one value instead of ending the line early
# or starting another option. Sourced by package-signed.sh; tests/curlcfg.js
# checks it against a real curl.
curl_cfg_quote() {
  local s="$1" bs='\' q='"'
  # Patterns quoted: bash 3.2 (macOS) reads an unquoted backslash pattern
  # from a variable as an escape and doubles nothing.
  s="${s//"$bs"/$bs$bs}"
  s="${s//"$q"/$bs$q}"
  s="${s//$'\n'/${bs}n}"
  s="${s//$'\r'/${bs}r}"
  s="${s//$'\t'/${bs}t}"
  s="${s//$'\v'/${bs}v}"
  printf '"%s"' "$s"
}
