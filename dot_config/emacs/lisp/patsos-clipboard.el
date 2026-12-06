;;; patsos-clipboard.el --- WSL clipboard bridge -*- lexical-binding: t; -*-
;;; Commentary:
;; Bridges the kill ring and the Windows clipboard when Emacs runs in WSL.
;; NOTE: `wsl-paste' spawns powershell.exe on every call, which is why
;; `save-interprogram-paste-before-kill' is turned off under WSL in
;; patsos-emacs.el.  If you run a GUI Emacs on WSLg the clipboard is already
;; shared with Windows and this whole module can go.
;;; Code:

(require 'patsos-util)
(require 'subr-x)

(when (patsos/is-wsl)
  (defun wsl-copy (text &optional _push)
    "Send TEXT to the Windows clipboard with clip.exe.
clip.exe reads stdin in the OEM code page unless it sees a UTF-16LE
BOM, so accents/kana would be garbled; send UTF-16LE with signature."
    (let ((process-connection-type nil)
          (coding-system-for-write 'utf-16le-with-signature))
      (let ((proc (start-process "clip" nil "clip.exe")))
        (process-send-string proc text)
        (process-send-eof proc))))

  (defun wsl-paste ()
    "Return the Windows clipboard text, or nil when it is empty.
powershell.exe would print in the OEM code page; force UTF-8 output."
    (let ((out (shell-command-to-string
                (concat "powershell.exe -NoProfile -command "
                        "\"[Console]::OutputEncoding=[Text.Encoding]::UTF8; "
                        "Get-Clipboard\""))))
      (setq out (string-remove-prefix "\ufeff" out))
      (unless (string-empty-p out)
        (replace-regexp-in-string "\r" "" (string-remove-suffix "\n" out)))))

  (setq interprogram-cut-function 'wsl-copy)
  (setq interprogram-paste-function 'wsl-paste)
  (message "WSL environment detected!"))

(provide 'patsos-clipboard)
;;; patsos-clipboard.el ends here
