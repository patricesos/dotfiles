;;; patsos-org.el --- Org-mode configuration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(defun patsos-apply-org ()
  "Apply Custom Orgmode Configuration."
  (when (and (boundp 'patsos-org-directory)
			 (boundp 'patsos-org-agenda-files))
	(setopt org-directory patsos-org-directory)
	(setopt org-agenda-files patsos-org-agenda-files)))

(defcustom patsos-org-agenda-files
  '("~/org/inbox.org" "~/org/tasks.org")
  "List of org agenda files."
  :type '(repeat string)
  :group 'patsos
  :set (lambda (symbol value)
		 (set-default symbol value)
		 (patsos-apply-org)))


(defcustom patsos-org-directory "~/org/"
  "Org Directory."
  :type 'string
  :group 'patsos
  :set (lambda (symbol value)
		 (set-default symbol value)
		 (patsos-apply-org)))

(setopt org-directory patsos-org-directory)

(use-package org
  :ensure nil
  :bind (("C-c o a" . org-agenda)
		 ("C-c o c" . org-capture))
  :config
  ;; (set-face-attribute 'org-level-1 nil :height 1.25)
  ;; (set-face-attribute 'org-level-2 nil :height 1.10)
  (setopt org-startup-folded 'fold)
  (setopt org-confirm-babel-evaluate nil)
  (setopt org-startup-indented t)
  ;; Inside :config so Org is not force-loaded at startup.
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((shell      . t)
     (emacs-lisp . t)
     (python     . t)
     (C          . t)
     (ruby       . t)
     (lua        . t)
     (makefile   . t)
     (plantuml   . t)))

  :custom
  (org-auto-align-tags nil)
  (org-hide-emphasis-markers t)
  (org-hide-leading-stars t)
  (org-ellipsis "...")
  (org-pretty-entities t)
  (org-src-fontify-natively t)
  (org-src-tab-acts-natively t)

  (org-agenda-files patsos-org-agenda-files)
  (org-agenda-hide-tags-regexp ".")
  (org-agenda-prefix-format
   '((agenda . " %i %-12:c%?-12t% s ")
	 (todo   . " ")
	 (tags   . " %i %-12:c")
	 (search . " %i %-12:c")))

  (org-attach-id-dir "~/org/attachements/")

  (org-capture-templates
   `(("i" "Inbox" entry (file "inbox.org")
	  ,(concat "* TODO %?\n"
			   "/Entered on/ %U"))
	 ("t" "Todo" entry (file+headline "~/org/inbox.org" "Inbox") "* TODO %?\n")
	 ("j" "Journal" entry (file+olp+datetree "~/org/journal.org") "* %U %?"))))

(defun org-capture-inbox ()
  "."
  (interactive)
  (call-interactively 'org-store-link)
  (org-capture nil "i"))


(setq org-todo-keyword-faces
	  (quote (("TODO" :foreground "red" :weight bold)
			  ("NEXT" :foreground "blue" :weight bold)
			  ("DONE" :foreground "forest green" :weight bold)
			  ("WAITING" :foreground "orange" :weight bold)
			  ("HOLD" :foreground "magenta" :weight bold)
			  ("CANCELLED" :foreground "forest green" :weight bold))))

;; (use-package org-bullets
;;   :init
;;   (org-bullets-mode)
;;   (add-hook 'org-mode-hook #'org-bullets-mode))

;; (define-key global-map (kbd "C-c c") 'org-capture)
;; (define-key global-map (kbd "C-c i") 'org-capture-inbox)
;; (define-key global-map (kbd "C-c a") 'org-agenda)

(use-package easy-hugo
  :straight t
  :defer t)

(use-package org-modern
  :straight t
  :hook (org-mode . org-modern-mode)
  :config
  (setopt org-modern-star 'fold)
  (setopt org-modern-fold-stars
		  '(("▸" . "▾")("▹" . "▿")))
  (setopt org-modern-cycle-stars nil)
  (setopt org-modern-block-name nil))


(provide 'patsos-org)
;;; patsos-org.el ends here.
