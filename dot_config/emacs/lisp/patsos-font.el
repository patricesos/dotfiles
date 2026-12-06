;;; patsos-font.el --- Font Confuguration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(defun patsos-apply-font ()
  "Apply a preferred font."
  (when (and (display-graphic-p)
			 (boundp 'patsos-font-name)
			 (boundp 'patsos-font-weight)
			 (boundp 'patsos-font-height))
	(set-face-attribute 'default nil
						:family patsos-font-name
						:weight patsos-font-weight
						:height patsos-font-height)))

(defcustom patsos-font-name "Source Code"
  "The name of the font."
  :type 'string
  :group 'patsos
  :set (lambda (symbol value)
		 (set-default symbol value)
		 (patsos-apply-font)))

(defcustom patsos-font-weight 'regular
  "The font  weight."
  :type 'symbol
  :group 'patsos
  :set (lambda (symbol value)
		 (set-default symbol value)
		 (patsos-apply-font)))

(defcustom patsos-font-height 120
  "The height of the font."
  :type 'integer
  :group 'patsos
  :set (lambda (symbol value)
		 (set-default symbol value)
		 (patsos-apply-font)))

(provide 'patsos-font)
;;; patsos-font.el ends here
