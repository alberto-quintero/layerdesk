# Aliases. terraform/aws replace the oh-my-zsh plugins used on the Mac.
# Deliberately no auto-approve variants (tfa!, tfd!): applies stay interactive.

# --- terraform ---
alias tf='terraform'
alias tfi='terraform init'
alias tfir='terraform init -reconfigure'
alias tfiu='terraform init -upgrade'
alias tff='terraform fmt'
alias tffr='terraform fmt -recursive'
alias tfv='terraform validate'
alias tfp='terraform plan'
alias tfa='terraform apply'
alias tfd='terraform destroy'
alias tfo='terraform output'
alias tfs='terraform state'
alias tfsl='terraform state list'
alias tfsh='terraform show'
alias tfc='terraform console'
alias tft='terraform test'
alias tfw='terraform workspace'
# init -> fmt -> validate -> plan in one go
tfcheck() { terraform init -input=false && terraform fmt -recursive && terraform validate && terraform plan "$@"; }

# --- aws (profile/region helpers, same names as the omz aws plugin) ---
aws_profiles() {
  [[ -r ${AWS_CONFIG_FILE:-$HOME/.aws/config} ]] || return 1
  sed -n 's/^\[profile \(.*\)\]$/\1/p; s/^\[default\]$/default/p' "${AWS_CONFIG_FILE:-$HOME/.aws/config}"
}
agp() { echo "${AWS_PROFILE:-<none>} ${AWS_REGION:+($AWS_REGION)}"; }
asp() {
  if [[ -z $1 ]]; then unset AWS_PROFILE AWS_DEFAULT_PROFILE; echo "AWS profile cleared"; return; fi
  export AWS_PROFILE=$1 AWS_DEFAULT_PROFILE=$1
  [[ $2 == login ]] && aws sso login --profile "$1"
  return 0
}
asr() {
  if [[ -z $1 ]]; then unset AWS_REGION AWS_DEFAULT_REGION; echo "AWS region cleared"; return; fi
  export AWS_REGION=$1 AWS_DEFAULT_REGION=$1
}
awho() { aws sts get-caller-identity --no-cli-pager --output table; }
_layerdesk_asp() { compadd -- $(aws_profiles 2>/dev/null); }
(( $+functions[compdef] )) && compdef _layerdesk_asp asp
export AWS_PAGER=""  # never page through less

# --- general ---
alias e='emacsclient -q'
alias et='emacsclient -t -a ""'
command -v nvim >/dev/null && alias vim='nvim'
if command -v lsd >/dev/null; then
  alias ls='lsd --group-dirs=first' l='lsd --group-dirs=first'
  alias ll='lsd -lah --group-dirs=first' la='lsd -a --group-dirs=first'
else
  alias ll='ls -lah' la='ls -A'
fi
alias ..='cd ..'
alias ...='cd ../..'
