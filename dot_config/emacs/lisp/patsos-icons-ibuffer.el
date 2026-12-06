;;; patsos-icons-ibuffer.el --- Icons column for ibuffer  -*- lexical-binding: t; -*-

;;; Commentary:
;; Adds an icon column to ibuffer using `patsos-icons'.

;;; Code:

(require 'patsos-icons)

(with-eval-after-load 'ibuffer
  (when (memq 'ibuffer patsos-icon-modules)

	(defun patsos-icons-ibuffer-for-buffer (buf)
	  "Return an icon for BUF: by file if visiting one, otherwise by mode."
	  (with-current-buffer buf
		(cond
		 (buffer-file-name
		  (patsos-icons-for-file buffer-file-name))
		 ((derived-mode-p 'dired-mode)
		  (patsos-icons-for-dir default-directory))
		 (t (patsos-icons-for-mode major-mode)))))

	(define-ibuffer-column patsos-icon
	  (:name " ")
	  (patsos-icons-ibuffer-for-buffer buffer))

	(setq ibuffer-formats
		  '((mark modified read-only locked " "
				  (patsos-icon 2 2 :left) " "
				  (name 30 30 :left :elide) " "
				  (size 9 -1 :right) " "
				  (mode 16 16 :left :elide) " "
				  filename-and-process)))))

(provide 'patsos-icons-ibuffer)
;;; patsos-icons-ibuffer.el ends here
