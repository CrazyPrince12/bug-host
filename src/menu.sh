#!/usr/bin/env bash
# menu.sh - Menu terminal de gestion du tunnel SSH.
# Commande : sudo vps-tunnel
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in "$SCRIPT_DIR/common.sh" "$SCRIPT_DIR/../common.sh" "/usr/local/sbin/vps-tunnel/common.sh"; do
  [ -f "$c" ] && { . "$c"; break; }
done

run() { "$INSTALL_PREFIX/scripts/$1.sh" "${@:2}"; }

show_status()   { run status; }
create_acct()   { run create-account; }
revoke_acct()   { run revoke-account; }
show_logs()     { run logs; }
diagnose()      { run diagnose; }
do_update()     { run update; }
do_backup()     { run backup; }
do_restore()    { run restore; }
do_uninstall()  { run uninstall; }

menu_whiptail() {
  local choice
  choice=$(whiptail --title "VPS Tunnel - Menu" --menu "Choisis une action :" 20 70 12 \
    "1" "Statut du service" \
    "2" "Créer un compte" \
    "3" "Révoquer un compte" \
    "4" "Journaux expurgés" \
    "5" "Diagnostic" \
    "6" "Sauvegarde" \
    "7" "Restauration" \
    "8" "Mise à jour" \
    "9" "Désinstallation" \
    "0" "Quitter" 3>&1 1>&2 2>&3)
  echo "$choice"
}

menu_select() {
  local choice
  while true; do
    echo ""
    echo "${C_BOLD}===== VPS Tunnel - Menu =====${C_RESET}"
    echo " 1) Statut du service"
    echo " 2) Créer un compte"
    echo " 3) Révoquer un compte"
    echo " 4) Journaux expurgés"
    echo " 5) Diagnostic"
    echo " 6) Sauvegarde"
    echo " 7) Restauration"
    echo " 8) Mise à jour"
    echo " 9) Désinstallation"
    echo " 0) Quitter"
    read -r -p "Choix [0-9] : " choice
    case "$choice" in
      1) show_status ;;
      2) create_acct ;;
      3) revoke_acct ;;
      4) show_logs ;;
      5) diagnose ;;
      6) do_backup ;;
      7) do_restore ;;
      8) do_update ;;
      9) do_uninstall ;;
      0|q|Q) info "Au revoir."; exit 0 ;;
      *) warn "Choix invalide." ;;
    esac
  done
}

main() {
  require_root
  if command -v whiptail >/dev/null 2>&1 && [ -t 1 ] && [ "${VPS_TUNNEL_NOWHIP:-0}" != "1" ]; then
    while true; do
      c="$(menu_whiptail)"
      case "$c" in
        1) show_status ;; 2) create_acct ;; 3) revoke_acct ;; 4) show_logs ;;
        5) diagnose ;; 6) do_backup ;; 7) do_restore ;; 8) do_update ;;
        9) do_uninstall ;; "") info "Annulé."; exit 0 ;; *) break ;;
      esac
    done
    # Si whiptail a retourné un choix non géré, retombe sur select
    VPS_TUNNEL_NOWHIP=1 menu_select
  else
    menu_select
  fi
}

main "$@"
