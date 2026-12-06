;;; patsos-sidebar.el --- Dock unique à onglets : Files | Outline -*- lexical-binding: t; coding: utf-8; -*-

;;; Commentary:

;; Un seul panneau latéral qui change de vue, comme la barre d'activité de
;; VS Code : un onglet "Files" (`patsos-filetree') et un onglet "Outline"
;; (`patsos-outline') se partagent la même fenêtre.  Une ligne d'en-tête
;; cliquable `Files | Outline' indique la vue active et permet de basculer.
;;
;; Les deux modules restent utilisables seuls : le dock se contente de leur
;; dire où s'afficher (`patsos-filetree-display-function' et
;; `patsos-outline-display-function').  La vue masquée libère ses ressources :
;; l'arbre mémorise ses dossiers dépliés et les retrouve au retour.
;;
;; Commandes :
;;   `patsos-sidebar-files'    montre l'onglet Files ; ferme le dock s'il est
;;                             déjà affiché
;;   `patsos-sidebar-outline'  idem pour l'onglet Outline
;;   `patsos-sidebar-toggle'   ouvre / ferme le dock (dernier onglet utilisé)
;;   `patsos-sidebar-next-tab' passe à l'autre onglet
;;
;; Touches dans les panneaux une fois le dock utilisé :
;;   1 / 2        onglet Files / Outline
;;   q            ferme le dock
;;
;; Emprunts à sr-speedbar : la largeur donnée au dock est mémorisée d'une
;; ouverture à l'autre, et le dock peut être ignoré par `other-window'.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'patsos-filetree)
(require 'patsos-outline)

;;;; Options

(defgroup patsos-sidebar nil
  "Dock unique à onglets : Files | Outline."
  :group 'convenience
  :prefix "patsos-sidebar-")

(defcustom patsos-sidebar-side 'left
  "Côté de la fenêtre où afficher le dock."
  :type '(choice (const left) (const right))
  :group 'patsos-sidebar)

(defcustom patsos-sidebar-width 32
  "Largeur par défaut du dock.
Un entier est un nombre de colonnes.  Un flottant entre 0 et 1 est une
fraction de la largeur du cadre (0.2 = 20 %)."
  :type '(choice (integer :tag "Colonnes")
				 (float :tag "Fraction du cadre"))
  :group 'patsos-sidebar)

(defcustom patsos-sidebar-remember-width t
  "Si non-nil, le dock se rouvre avec la largeur qu'il avait à la fermeture."
  :type 'boolean
  :group 'patsos-sidebar)

(defcustom patsos-sidebar-skip-other-window nil
  "Si non-nil, `other-window' (C-x o) ignore le dock."
  :type 'boolean
  :group 'patsos-sidebar)

(defcustom patsos-sidebar-default-tab 'files
  "Onglet affiché à la première ouverture."
  :type '(choice (const files) (const outline))
  :group 'patsos-sidebar)

;;;; Faces

(defface patsos-sidebar-tab
  '((t :inherit (shadow header-line)))
  "Face d'un onglet inactif."
  :group 'patsos-sidebar)

(defface patsos-sidebar-tab-active
  '((t :inherit header-line :weight bold :underline t))
  "Face de l'onglet actif."
  :group 'patsos-sidebar)

(defface patsos-sidebar-tab-hover
  '((t :inherit hl-line))
  "Face d'un onglet survolé par la souris."
  :group 'patsos-sidebar)

;;;; État

(defvar patsos-sidebar--last-tab nil
  "Dernier onglet affiché (`files' ou `outline').")

(defvar patsos-sidebar--last-width nil
  "Largeur (colonnes) du dock à sa dernière fermeture.")

;;;; Fenêtre et onglets

(defun patsos-sidebar--window ()
  "Fenêtre du dock, ou nil."
  (cl-find-if (lambda (w) (window-parameter w 'patsos-sidebar))
			  (window-list nil 'no-minibuf)))

(defun patsos-sidebar--tab-of-buffer (buf)
  "Onglet (`files' ou `outline') qu'affiche BUF, ou nil."
  (let ((name (buffer-name buf)))
	(cond ((equal name patsos-filetree-buffer-name) 'files)
		  ((equal name patsos-outline-buffer-name) 'outline))))

(defun patsos-sidebar--active-tab (&optional win)
  "Onglet affiché dans WIN (par défaut le dock), ou nil."
  (when-let* ((w (or win (patsos-sidebar--window))))
	(patsos-sidebar--tab-of-buffer (window-buffer w))))

(defun patsos-sidebar--width-columns ()
  "Largeur du dock en colonnes."
  (cond ((and patsos-sidebar-remember-width patsos-sidebar--last-width)
		 patsos-sidebar--last-width)
		((floatp patsos-sidebar-width)
		 (max 10 (round (* patsos-sidebar-width (frame-width)))))
		(t patsos-sidebar-width)))

(defun patsos-sidebar--remember-width ()
  "Mémorise la largeur du dock (appelé avant la fermeture d'un panneau)."
  (when-let* ((w (patsos-sidebar--window)))
	(when patsos-sidebar-remember-width
	  (setq patsos-sidebar--last-width (window-total-width w)))))

(add-hook 'patsos-filetree-close-hook #'patsos-sidebar--remember-width)
(add-hook 'patsos-outline-close-hook #'patsos-sidebar--remember-width)

(defun patsos-sidebar--source ()
  "Buffer de fichier à prendre comme source : le courant, sinon le dernier connu."
  (let ((cur (current-buffer)))
	(cond ((buffer-file-name cur) cur)
		  ((buffer-live-p patsos-filetree--source) patsos-filetree--source)
		  ((buffer-live-p patsos-outline--source) patsos-outline--source)
		  (t cur))))

;;;; En-tête à onglets

(defun patsos-sidebar--click-files (_event)
  "Clic sur l'onglet Files."
  (interactive "e")
  (patsos-sidebar-show 'files))

(defun patsos-sidebar--click-outline (_event)
  "Clic sur l'onglet Outline."
  (interactive "e")
  (patsos-sidebar-show 'outline))

(defvar patsos-sidebar--files-map
  (let ((m (make-sparse-keymap)))
	(define-key m [header-line mouse-1] #'patsos-sidebar--click-files)
	m)
  "Keymap de l'onglet Files.")

(defvar patsos-sidebar--outline-map
  (let ((m (make-sparse-keymap)))
	(define-key m [header-line mouse-1] #'patsos-sidebar--click-outline)
	m)
  "Keymap de l'onglet Outline.")

(defun patsos-sidebar--tab-string (label active map)
  "Texte cliquable de l'onglet LABEL ; ACTIVE s'il est affiché ; MAP sa keymap."
  (propertize (concat " " label " ")
			  'face (if active 'patsos-sidebar-tab-active 'patsos-sidebar-tab)
			  'mouse-face 'patsos-sidebar-tab-hover
			  'help-echo (format "Afficher %s" label)
			  'keymap map))

(defun patsos-sidebar--header ()
  "Contenu de la ligne d'en-tête du dock (le buffer courant est la vue affichée)."
  (let ((active (patsos-sidebar--tab-of-buffer (current-buffer))))
	(list (patsos-sidebar--tab-string "Files" (eq active 'files)
									  patsos-sidebar--files-map)
		  (propertize "\u2502" 'face 'shadow)
		  (patsos-sidebar--tab-string "Outline" (eq active 'outline)
									  patsos-sidebar--outline-map))))

;;;; Affichage

(defun patsos-sidebar--display (buf)
  "Affiche BUF dans le dock, qu'on crée au besoin.  Retourne la fenêtre."
  (let ((win (patsos-sidebar--window)))
	(if win
		(progn
		  (set-window-dedicated-p win nil)
		  (set-window-buffer win buf)
		  (set-window-dedicated-p win t)
		  win)
	  (display-buffer-in-side-window
	   buf `((side . ,patsos-sidebar-side)
			 (slot . 0)
			 (window-width . ,(patsos-sidebar--width-columns))
			 (preserve-size . (t . nil))
			 (dedicated . t)
			 (window-parameters
			  . ((patsos-sidebar . t)
				 (no-delete-other-windows . t)
				 (no-other-window . ,patsos-sidebar-skip-other-window)
				 (header-line-format . (:eval (patsos-sidebar--header))))))))))

(defun patsos-sidebar--close-standalone ()
  "Ferme les panneaux autonomes affichés hors du dock."
  (let ((fw (patsos-filetree--window))
		(ow (patsos-outline--window)))
	(when (and fw (not (window-parameter fw 'patsos-sidebar)))
	  (patsos-filetree-close))
	(when (and ow (not (window-parameter ow 'patsos-sidebar)))
	  (patsos-outline-close))))

(defun patsos-sidebar--install-keys ()
  "Ajoute les touches 1 et 2 aux deux panneaux (sans effet si déjà fait)."
  (dolist (map (list patsos-filetree-key-map patsos-outline-mode-map))
	(define-key map (kbd "1") #'patsos-sidebar-show-files)
	(define-key map (kbd "2") #'patsos-sidebar-show-outline)))

;;;; Commandes

(defun patsos-sidebar-show (tab)
  "Affiche l'onglet TAB (`files' ou `outline') dans le dock, ouvert au besoin."
  (unless (memq tab '(files outline))
	(user-error "Onglet inconnu : %S" tab))
  (let ((src (patsos-sidebar--source))
		(cur (patsos-sidebar--active-tab)))
	(unless (eq cur tab)
	  (patsos-sidebar--close-standalone)
	  (with-current-buffer src
		(let ((patsos-filetree-display-function #'patsos-sidebar--display)
			  (patsos-outline-display-function #'patsos-sidebar--display))
		  (if (eq tab 'files)
			  (patsos-filetree-open)
			(patsos-outline-open))))
	  ;; La vue qu'on vient de quitter libère ses ressources.
	  (when (eq cur 'files)
		(patsos-filetree-hide))
	  (setq patsos-sidebar--last-tab tab)
	  (patsos-sidebar--install-keys))
	(patsos-sidebar--window)))

(defun patsos-sidebar-show-files ()
  "Montre l'onglet Files du dock."
  (interactive)
  (patsos-sidebar-show 'files))

(defun patsos-sidebar-show-outline ()
  "Montre l'onglet Outline du dock."
  (interactive)
  (patsos-sidebar-show 'outline))

(defun patsos-sidebar-close ()
  "Ferme le dock."
  (interactive)
  (when-let* ((win (patsos-sidebar--window)))
	(pcase (patsos-sidebar--active-tab win)
	  ('files (patsos-filetree-close))
	  ('outline (patsos-outline-close))
	  (_ (delete-window win)))))

;;;###autoload
(defun patsos-sidebar-toggle ()
  "Ouvre le dock sur le dernier onglet utilisé, ou le ferme."
  (interactive)
  (if (patsos-sidebar--window)
	  (patsos-sidebar-close)
	(patsos-sidebar-show (or patsos-sidebar--last-tab patsos-sidebar-default-tab))))

;;;###autoload
(defun patsos-sidebar-files ()
  "Montre l'onglet Files ; ferme le dock s'il est déjà affiché."
  (interactive)
  (if (eq (patsos-sidebar--active-tab) 'files)
	  (patsos-sidebar-close)
	(patsos-sidebar-show 'files)))

;;;###autoload
(defun patsos-sidebar-outline ()
  "Montre l'onglet Outline ; ferme le dock s'il est déjà affiché."
  (interactive)
  (if (eq (patsos-sidebar--active-tab) 'outline)
	  (patsos-sidebar-close)
	(patsos-sidebar-show 'outline)))

(defun patsos-sidebar-next-tab ()
  "Passe à l'autre onglet du dock."
  (interactive)
  (patsos-sidebar-show (if (eq (patsos-sidebar--active-tab) 'files)
						   'outline
						 'files)))

;; Exemple de raccourcis (à adapter à ta config) :
;; (global-set-key (kbd "<f7>") #'patsos-sidebar-files)
;; (global-set-key (kbd "<f8>") #'patsos-sidebar-outline)

(provide 'patsos-sidebar)
;;; patsos-sidebar.el ends here
