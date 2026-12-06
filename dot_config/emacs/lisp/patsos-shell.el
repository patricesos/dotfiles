;;; patsos-shell.el --- Shell Configuration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

;; ghostel on Windows: MSYS2 bash when Emacs was started from a UCRT64 shell,
;; PowerShell 7 otherwise.  ("/usr/bin/bash" is not a path native Windows Emacs
;; understands, so the real <msys2-root>/usr/bin/bash.exe is used.)
(defcustom patsos-ghostel-bash-in-ucrt t
  "Non-nil: ghostel uses MSYS2 bash when Emacs was launched from UCRT64."
  :type 'boolean
  :group 'patsos)

(defun patsos--launched-in-ucrt-p ()
  "Non-nil when Emacs was started from an MSYS2 UCRT64 shell.
Looks at `initial-environment': the MSYSTEM that patsos-mingw sets later
must not count, or every launch would look like a UCRT64 one."
  (let ((process-environment initial-environment))
	(equal (getenv "MSYSTEM") "UCRT64")))

(defun patsos--msys2-bash ()
  "Path of MSYS2's bash.exe, or nil."
  (let ((root-bash (and (boundp 'patsos-msys2-root)
						(expand-file-name "usr/bin/bash.exe" patsos-msys2-root)))
		(found (executable-find "bash")))
	(cond ((and root-bash (file-executable-p root-bash)) root-bash)
		  ;; PATH of a UCRT64 shell; ignore System32's WSL launcher bash.exe.
		  ((and found (string-match-p "/usr/bin/" (subst-char-in-string ?\\ ?/ found)))
		   found))))

(defun patsos--ghostel-windows-shell ()
  "Shell program for ghostel on Windows."
  (or (and patsos-ghostel-bash-in-ucrt
		   (patsos--launched-in-ucrt-p)
		   (patsos--msys2-bash))
	  "pwsh"))

(use-package ghostel
  :straight t
  ;; Deferred: on first load ghostel asks to download/compile its native
  ;; module, which blocks Emacs.  Run M-x ghostel-download-module once.
  :defer t
  :commands (ghostel)
  :config
  (when (eq system-type 'windows-nt)
	(setq ghostel-shell (patsos--ghostel-windows-shell)))
  :custom
  (ghostel-keymap-exceptions '("M-o" "C-c" "C-x" "C-u" "C-h" "M-x" "M-:" "C-\\")))

(global-set-key (kbd "C-c sg") ( lambda () (interactive) (ghostel "")))

(use-package tramp
  :ensure nil
  :config
  ;; (setq exec-path (cons "C:/Windows/System32/OpenSSH/" exec-path))
  ;; (setenv "PATH" (concat "C:\\Windows\\System32\\OpenSSH\\;" (getenv "PATH")))
  (setq tramp-default-method "ssh")
  (setq tramp-terminal-type "dumb"))

(provide 'patsos-shell)
;;; patsos-shell.el ends here
