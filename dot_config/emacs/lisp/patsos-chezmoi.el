;;; patsos-chezmoi.el --- chezmoi integration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:




(use-package chezmoi
  :straight t
  :init
  ;; Prefix map: C-c C <key>
  (defvar patsos-chezmoi-map (make-sparse-keymap)
	"Keymap for chezmoi commands.")
  (global-set-key (kbd "C-c C") patsos-chezmoi-map)

  :bind (:map patsos-chezmoi-map
			  ("s" . chezmoi-write)                   ; save + apply
			  ("g" . chezmoi-magit-status)            ; git status on source repo
			  ("d" . chezmoi-diff)
			  ("e" . chezmoi-ediff)
			  ("f" . chezmoi-find)                    ; open source file
			  ("i" . chezmoi-sync-files)
			  ("o" . chezmoi-open-other)              ; jump source <-> target
			  ("t" . chezmoi-template-buffer-display)
			  ("c" . chezmoi-mode))

  :config
  ;; Display template values in all source buffers.
  (setq chezmoi-template-display-p t)

  ;; Turn off ligatures in chezmoi buffers (only if ligature.el is installed).
  (when (fboundp 'ligature-mode)
	(add-hook 'chezmoi-mode-hook
			  (lambda () (ligature-mode (if chezmoi-mode -1 1))))))

(defvar patsos-chezmoi-source-dir
  (expand-file-name "~/.local/share/chezmoi/")
  "CHEZMOI source directory (run `chezmoi source-path' to confirm).")

(defvar patsos-chezmoi-target-dir
  (expand-file-name "~/.config/emacs/"))

(defvar patsos-chezmoi--queue nil "Pending (FILE . ARGS) jobs.")
(defvar patsos-chezmoi--proc nil "Currently running chezmoi process.")
(defvar patsos-chezmoi--timer nil)

(defun patsos-chezmoi--run (file &rest args)
  "Queue `chezmoi ARGS...' (FILE is for messages); runs one job at a time."
  (let ((job (cons file args)))
	(setq patsos-chezmoi--queue
		  (append (delete job patsos-chezmoi--queue) (list job)))
	(when (timerp patsos-chezmoi--timer)
	  (cancel-timer patsos-chezmoi--timer))
	(setq patsos-chezmoi--timer
		  (run-with-idle-timer 0.5 nil #'patsos-chezmoi--next))))

(defun patsos-chezmoi--next ()
  "."
  (unless (process-live-p patsos-chezmoi--proc)
	(when-let* ((job (pop patsos-chezmoi--queue)))
	  (let* ((file (car job))
			 (args (cdr job))
			 (buf (generate-new-buffer " *chezmoi-out*"))
			 (proc (apply #'start-process "chezmoi" buf "chezmoi" args)))
		(setq patsos-chezmoi--proc proc)
		(set-process-query-on-exit-flag proc nil)
		(set-process-sentinel
		 proc
		 (lambda (p _event)
		   (when (memq (process-status p) '(exit signal))
			 (unless (zerop (process-exit-status p))
			   (message "chezmoi %s failed for %s: %s"
						(car args) (file-name-nondirectory file)
						(with-current-buffer buf (string-trim (buffer-string)))))
			 (kill-buffer buf)
			 (patsos-chezmoi--next))))))))

(defun patsos-chezmoi-sync-on-save ()
  "Keep chezmoi source and target in sync in both directions.
Saving a live config file re-adds it to the source.
Saving a source file applies it to the live config."
  (when (and buffer-file-name (executable-find "chezmoi"))
	(let ((file (expand-file-name buffer-file-name)))
	  (cond
	   ;; Target -> source
	   ((and (string-prefix-p patsos-chezmoi-target-dir file)
			 (not (string-match-p
				   "/\\(straight\\|elpa\\|eln-cache\\|transient\\|auto-save-list\\)/"
				   file)))
		(patsos-chezmoi--run file "re-add" file))
	   ;; Source -> target
	   ((and (string-prefix-p patsos-chezmoi-source-dir file)
			 (not (string-match-p "/\\.git/" file)))
		(patsos-chezmoi--run file "apply" "--source-path" file))))))

(defun patsos-chezmoi-add-current ()
  "Start tracking the current file in chezmoi (for new modules)."
  (interactive)
  (patsos-chezmoi--run buffer-file-name "add" buffer-file-name)
  (message "chezmoi: adding %s" (file-name-nondirectory buffer-file-name)))

(add-hook 'after-save-hook #'patsos-chezmoi-sync-on-save)
(define-key patsos-chezmoi-map (kbd "a") #'patsos-chezmoi-add-current)

(provide 'patsos-chezmoi)
;;; patsos-chezmoi.el ends here
