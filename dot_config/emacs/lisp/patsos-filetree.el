;;; patsos-filetree.el --- Explorateur de fichiers façon VS Code (speedbar) -*- lexical-binding: t; coding: utf-8; -*-

;;; Commentary:

;; Panneau latéral qui affiche l'arborescence du projet, comme le volet
;; "Explorateur" de VS Code.  Aucun paquet externe : tout repose sur les
;; composants internes d'Emacs.
;;
;;   - speedbar fournit le rendu de l'arbre et le dépliage des dossiers,
;;     mais dans une fenêtre latérale ordinaire (pas de frame séparée) ;
;;   - project.el donne la racine (sinon : le dossier du fichier) ;
;;   - `patsos-outline' (s'il est chargé) fournit les symboles : le fichier
;;     courant se déplie en fonctions, classes et variables, avec les mêmes
;;     icônes que le panneau Outline.
;;
;; Commandes :
;;   `patsos-filetree-toggle'  ouvre / ferme le panneau
;;
;; Touches dans le panneau :
;;   RET / clic   ouvrir le fichier, ou plier / déplier le dossier
;;   o            aperçu du fichier (garde le focus ici)
;;   TAB          plier / déplier (dossier, fichier courant ou symbole)
;;   n / p        ligne suivante / précédente
;;   r            révéler le fichier courant (déplie ses dossiers)
;;   c            choisir une autre racine
;;   ^            racine = dossier parent
;;   .            revenir à la racine du projet
;;   H            afficher / cacher les fichiers cachés
;;   s            afficher / cacher les symboles sous le fichier courant
;;   g            rafraîchir depuis le disque      q   fermer
;;
;; Les touches de speedbar non masquées (D supprimer, R renommer, C copier...)
;; restent disponibles.
;;
;; Attention : le panneau utilise `speedbar-buffer'.  Évite de lancer en même
;; temps le `speedbar' classique (M-x speedbar).

;;; Code:

(require 'speedbar)
(require 'project)
(require 'cl-lib)
(require 'subr-x)
(require 'pulse)
(require 'patsos-outline nil t)

(declare-function patsos-outline-symbols "patsos-outline")
(declare-function patsos-outline-kind-icon "patsos-outline")

(defvar dframe-attached-frame)

;;;; Options

(defgroup patsos-filetree nil
  "Explorateur de fichiers façon VS Code."
  :group 'convenience
  :prefix "patsos-filetree-")

(defcustom patsos-filetree-side 'left
  "Côté de la fenêtre où afficher le panneau."
  :type '(choice (const left) (const right))
  :group 'patsos-filetree)

(defcustom patsos-filetree-width 30
  "Largeur par défaut du panneau.
Un entier est un nombre de colonnes.  Un flottant entre 0 et 1 est une
fraction de la largeur du cadre (0.2 = 20 %)."
  :type '(choice (integer :tag "Colonnes")
				 (float :tag "Fraction du cadre"))
  :group 'patsos-filetree)

(defcustom patsos-filetree-text-scale 0
  "Échelle du texte dans le panneau (comme `text-scale-adjust').
0 = même taille que le reste, -1 = un cran plus petit, etc."
  :type 'integer
  :group 'patsos-filetree)

(defcustom patsos-filetree-match-modeline-height t
  "Si non-nil, le mode-line du panneau a la même hauteur que celui de la source.
La hauteur est lue sur la fenêtre source (en pixels), donc ça suit
`doom-modeline-height' sans en dépendre."
  :type 'boolean
  :group 'patsos-filetree)

(defcustom patsos-filetree-idle-delay 0.5
  "Délai d'inactivité (secondes) avant de suivre le buffer courant."
  :type 'number
  :group 'patsos-filetree)

(defcustom patsos-filetree-follow-file t
  "Si non-nil, surligne dans le panneau le fichier du buffer courant.
Seuls les fichiers déjà visibles (dossiers dépliés) sont suivis."
  :type 'boolean
  :group 'patsos-filetree)

(defcustom patsos-filetree-auto-reveal nil
  "Si non-nil, déplie automatiquement les dossiers du fichier courant."
  :type 'boolean
  :group 'patsos-filetree)

(defcustom patsos-filetree-show-symbols t
  "Si non-nil, déplie sous le fichier courant la liste de ses symboles.
Les symboles (fonctions, classes, variables) viennent de
`patsos-outline-symbols' : sans `patsos-outline', cette option ne fait rien."
  :type 'boolean
  :group 'patsos-filetree)

(defcustom patsos-filetree-show-hidden nil
  "Si non-nil, affiche aussi les fichiers et dossiers cachés (.env...)."
  :type 'boolean
  :group 'patsos-filetree)

(defcustom patsos-filetree-root-function #'patsos-filetree-default-root
  "Fonction qui donne la racine de l'arbre pour un buffer.
Elle reçoit le buffer et retourne un nom de dossier."
  :type 'function
  :group 'patsos-filetree)

(defcustom patsos-filetree-display-function
  #'patsos-filetree--display-side-window
  "Fonction qui affiche le buffer du panneau et retourne sa fenêtre.
Elle reçoit le buffer.  Par défaut le panneau a sa propre fenêtre latérale ;
`patsos-sidebar' la remplace pour partager une fenêtre avec l'Outline."
  :type 'function
  :group 'patsos-filetree)

(defcustom patsos-filetree-close-hook nil
  "Fonctions appelées juste avant la fermeture du panneau."
  :type 'hook
  :group 'patsos-filetree)

(defcustom patsos-filetree-icons
  '((open   . "\u25BE")
	(closed . "\u25B8")
	(file   . " "))
  "Icônes de l'arbre : dossier ouvert, dossier fermé, fichier."
  :type '(alist :key-type symbol :value-type string)
  :group 'patsos-filetree)

;;;; Faces

(defface patsos-filetree-title
  '((t :inherit font-lock-comment-face :weight bold))
  "Face du titre (nom de la racine)."
  :group 'patsos-filetree)

(defface patsos-filetree-current
  '((t :inherit hl-line :weight bold))
  "Face de la ligne du fichier courant."
  :group 'patsos-filetree)

(defface patsos-filetree-current-symbol
  '((t :inherit hl-line :weight bold))
  "Face de la ligne du symbole sous le curseur."
  :group 'patsos-filetree)

(defface patsos-filetree-mouse
  '((t :inherit hl-line))
  "Face de la ligne survolée par la souris (remplace celle de speedbar)."
  :group 'patsos-filetree)

(defface patsos-filetree-arrow
  '((t :inherit shadow))
  "Face des flèches et icônes de l'arbre."
  :group 'patsos-filetree)

;;;; État interne

(defconst patsos-filetree-buffer-name "*Filetree*"
  "Nom du buffer du panneau.")

(defvar patsos-filetree--root nil
  "Racine actuellement affichée (avec / final).")

(defvar patsos-filetree--root-locked nil
  "Non-nil si la racine a été choisie à la main (elle ne suit plus le buffer).")

(defvar patsos-filetree--source nil
  "Dernier buffer de fichier visité (cible des ouvertures).")

(defvar patsos-filetree--saved-expanded nil
  "Dossiers dépliés mémorisés à la fermeture du panneau.")

(defvar patsos-filetree--last-file nil
  "Dernier fichier surligné par le suivi.")

(defvar patsos-filetree--timer nil
  "Timer de suivi du buffer courant.")

(defvar patsos-filetree--sym-state nil
  "Dernier état (SOURCE TICK VISIBLE) des symboles affichés.")

(defvar patsos-filetree--sym-collapsed (make-hash-table :test 'equal)
  "Noeuds de symboles repliés, clés (FICHIER . CHEMIN) ou (FICHIER . file).")

(defvar patsos-filetree--last-symbol nil
  "Dernier symbole surligné par le suivi du curseur.")

(defvar-local patsos-filetree--symbols nil
  "Symboles affichés sous le fichier courant (liste de plists).")

(defvar-local patsos-filetree--sym-overlay nil
  "Overlay qui marque le symbole sous le curseur dans le panneau.")

(defvar-local patsos-filetree--overlay nil
  "Overlay qui marque le fichier courant dans le panneau.")

(defvar-local patsos-filetree--composed nil
  "Keymap locale composée (nos touches + celles de speedbar).")

;;;; Configuration speedbar

(defmacro patsos-filetree--with-speedbar (&rest body)
  "Exécute BODY avec la configuration speedbar du panneau.
Rien n'est modifié globalement : tout est lié dynamiquement."
  (declare (indent 0))
  `(let ((speedbar-show-unknown-files t)
		 ;; Ce filtre cache les noms commençant par un point.  Les autres
		 ;; (., .., .o, ~, .elc...) restent actifs, ainsi que .git.
		 (speedbar-directory-unshown-regexp
		  (if patsos-filetree-show-hidden "\\`a\\`" speedbar-directory-unshown-regexp))
		 (speedbar-frame (selected-frame))
		 (dframe-attached-frame (selected-frame)))
	 ;; speedbar recentre l'arbre tout seul après chaque dépliage : on s'en
	 ;; passe, `patsos-filetree--reveal' gère le défilement.
	 (cl-letf (((symbol-function 'speedbar-center-buffer-smartly) #'ignore))
	   ,@body)))

(defun patsos-filetree--buffer ()
  "Buffer du panneau, ou nil."
  (get-buffer patsos-filetree-buffer-name))

(defun patsos-filetree--window ()
  "Fenêtre du panneau, ou nil."
  (get-buffer-window patsos-filetree-buffer-name))

(defun patsos-filetree--width-columns ()
  "Largeur du panneau en colonnes, d'après `patsos-filetree-width'."
  (if (floatp patsos-filetree-width)
	  (max 10 (round (* patsos-filetree-width (frame-width))))
	patsos-filetree-width))

;;;; Racine

(defun patsos-filetree-default-root (&optional buf)
  "Racine pour BUF : racine du projet (project.el), sinon son dossier."
  (with-current-buffer (or buf (current-buffer))
	(let ((dir (expand-file-name default-directory)))
	  (file-name-as-directory
	   (or (and (not (file-remote-p dir))
				(when-let* ((pr (ignore-errors (project-current))))
				  (expand-file-name
				   (if (fboundp 'project-root)
					   (project-root pr)
					 (with-no-warnings (car (project-roots pr)))))))
		   dir)))))

(defun patsos-filetree--source-candidate-p (buf)
  "Non-nil si BUF est un buffer de fichier utilisable comme source."
  (and (buffer-live-p buf)
	   (not (minibufferp buf))
	   (not (string= (buffer-name buf) patsos-filetree-buffer-name))
	   (buffer-file-name buf)))

;;;; Parcours des lignes

(defun patsos-filetree--symbol-at-point ()
  "Entrée de symbole de la ligne courante, ou nil."
  (get-text-property (line-beginning-position) 'patsos-filetree-symbol))

(defun patsos-filetree--file-at-point ()
  "Chemin du fichier ou dossier de la ligne courante, ou nil.
Les lignes de symboles ne sont pas des fichiers."
  (unless (patsos-filetree--symbol-at-point)
	(ignore-errors (speedbar-line-file))))

(defun patsos-filetree--find-line (path)
  "Position du début de la ligne de PATH dans le panneau, ou nil."
  (save-excursion
	(goto-char (point-min))
	(forward-line 1)
	(catch 'found
	  (while (not (eobp))
		(when (equal (patsos-filetree--file-at-point) path)
		  (throw 'found (line-beginning-position)))
		(forward-line 1)))))

(defun patsos-filetree--expanded-dirs ()
  "Liste des dossiers actuellement dépliés."
  (when-let* ((buf (patsos-filetree--buffer)))
	(with-current-buffer buf
	  (save-excursion
		(goto-char (point-min))
		(forward-line 1)
		(let (res)
		  (while (not (eobp))
			(when (looking-at "[0-9]+: *<-")
			  (when-let* ((f (patsos-filetree--file-at-point)))
				(push f res)))
			(forward-line 1))
		  (nreverse res))))))

(defun patsos-filetree--expand-path (path)
  "Déplie le dossier PATH s'il est visible et replié."
  (when-let* ((pos (patsos-filetree--find-line path)))
	(save-excursion
	  (goto-char pos)
	  (when (looking-at "[0-9]+: *<\\+>")
		(speedbar-toggle-line-expansion)))))

;;;; Rendu

(defun patsos-filetree--prettify ()
  "Remplace par des flèches le préfixe `0:<+> ' de speedbar (affichage seul)."
  (with-current-buffer (patsos-filetree--buffer)
	(let ((inhibit-read-only t)
		  (inhibit-modification-hooks t)
		  (modified (buffer-modified-p)))
	  (save-excursion
		(remove-text-properties (point-min) (point-max) '(display nil))
		(goto-char (point-min))
		(when-let* ((root patsos-filetree--root))
		  (put-text-property
		   (line-beginning-position) (line-end-position) 'display
		   (propertize (concat " "
							   (upcase (file-name-nondirectory
										(directory-file-name root))))
					   'face 'patsos-filetree-title))
		  ;; La première ligne de speedbar est une suite de boutons (~, .config,
		  ;; ...) : cliquer sur le titre suivait donc le premier bouton.  On la
		  ;; rend inerte.
		  (remove-text-properties
		   (line-beginning-position) (line-end-position)
		   '(speedbar-function nil speedbar-token nil speedbar-text nil
							   mouse-face nil help-echo nil)))
		;; Survol de la souris : notre face à la place de speedbar-highlight-face.
		(let ((pos (point-min)))
		  (while (< pos (point-max))
			(let ((next (or (next-single-property-change pos 'mouse-face)
							(point-max))))
			  (when (eq (get-text-property pos 'mouse-face) 'speedbar-highlight-face)
				(put-text-property pos next 'mouse-face 'patsos-filetree-mouse))
			  (setq pos next))))
		(forward-line 1)
		(while (not (eobp))
		  (when (and (get-text-property (point) 'patsos-filetree-symbol)
					 (looking-at "[0-9]+: *> "))
			(put-text-property (match-beginning 0) (match-end 0) 'display
							   (get-text-property (point) 'patsos-display)))
		  (when (looking-at "\\([0-9]+\\):\\( *\\)\\([<[{]\\)\\(.\\)\\([]>}]\\) ")
			(let* ((depth (string-to-number (match-string 1)))
				   (open (match-string 3))
				   (mark (match-string 4))
				   (icon (cond
						  ((equal open "<")
						   (alist-get (if (equal mark "-") 'open 'closed)
									  patsos-filetree-icons))
						  ((equal open "[")
						   (alist-get 'file patsos-filetree-icons))
						  (t " "))))
			  (put-text-property
			   (match-beginning 0) (match-end 0) 'display
			   (concat (make-string (* 2 depth) ?\s)
					   (propertize icon 'face 'patsos-filetree-arrow)
					   " "))))
		  (forward-line 1)))
	  (set-buffer-modified-p modified))))

(defun patsos-filetree--reveal (win)
  "Règle le défilement du panneau dans WIN.
Si tout tient dans la fenêtre, affiche depuis le début ; sinon garde le
point visible, en le centrant au besoin."
  (when (window-live-p win)
	(with-current-buffer (window-buffer win)
	  (let ((height (window-body-height win))
			(lines (count-lines (point-min) (point-max))))
		(if (<= lines height)
			(set-window-start win (point-min))
		  (unless (pos-visible-in-window-p (window-point win) win)
			(save-excursion
			  (goto-char (window-point win))
			  (forward-line (- (/ height 2)))
			  (set-window-start win (line-beginning-position)))))))))

(defun patsos-filetree-refresh (&optional reset)
  "Reconstruit l'arbre depuis le disque, en gardant les dossiers dépliés.
Avec RESET (préfixe en interactif), tout est replié."
  (interactive "P")
  (when-let* ((buf (patsos-filetree--buffer)))
	(when patsos-filetree--root
	  (let* ((expanded (unless reset
						 (if (> (buffer-size buf) 0)
							 (patsos-filetree--expanded-dirs)
						   patsos-filetree--saved-expanded)))
			 (win (get-buffer-window buf))
			 (line (with-current-buffer buf
					 (line-number-at-pos (if win (window-point win) (point)))))
			 (root patsos-filetree--root))
		(setq speedbar-buffer buf
			  speedbar-directory-contents-alist nil
			  speedbar-shown-directories nil
			  speedbar-full-text-cache nil)
		(with-temp-buffer
		  (setq default-directory root)
		  (patsos-filetree--with-speedbar
			(speedbar-update-directory-contents)))
		(with-current-buffer buf
		  (patsos-filetree--with-speedbar
			(dolist (d (sort (copy-sequence expanded) #'string<))
			  (patsos-filetree--expand-path d)))
		  (patsos-filetree--prettify)
		  (goto-char (point-min))
		  (forward-line (1- line))
		  (when win
			(set-window-point win (point))
			(patsos-filetree--reveal win)))
		(setq patsos-filetree--last-file nil)
		(patsos-filetree--follow)
		(patsos-filetree--update-highlight)
		(patsos-filetree--update-symbols t)
		(patsos-filetree--follow-symbol)))))

(defun patsos-filetree--set-root (root &optional lock)
  "Change la racine en ROOT (et la verrouille si LOCK), puis redessine."
  (setq patsos-filetree--root (file-name-as-directory (expand-file-name root))
		patsos-filetree--saved-expanded nil)
  (when lock (setq patsos-filetree--root-locked t))
  (patsos-filetree-refresh t))

;;;; Suivi du fichier courant

(defun patsos-filetree--update-highlight ()
  "Place l'overlay sur la ligne du fichier courant (la retire si invisible).
Ne déplace pas le point."
  (when-let* ((buf (patsos-filetree--buffer)))
	(with-current-buffer buf
	  (let* ((file (and patsos-filetree-follow-file
						(buffer-live-p patsos-filetree--source)
						(buffer-file-name patsos-filetree--source)))
			 (pos (and file (patsos-filetree--find-line (expand-file-name file)))))
		(if (not pos)
			(when (overlayp patsos-filetree--overlay)
			  (delete-overlay patsos-filetree--overlay))
		  (unless (overlayp patsos-filetree--overlay)
			(setq patsos-filetree--overlay (make-overlay pos pos))
			(overlay-put patsos-filetree--overlay 'face 'patsos-filetree-current)
			(overlay-put patsos-filetree--overlay 'priority 10))
		  (save-excursion
			(goto-char pos)
			(move-overlay patsos-filetree--overlay
						  (line-beginning-position)
						  (min (point-max) (1+ (line-end-position))))))
		pos))))

(defun patsos-filetree--follow (&optional force)
  "Surligne le fichier du buffer source et y amène le point du panneau.
Le point ne bouge que si le fichier a changé depuis le dernier suivi (ou
FORCE) et que le panneau n'est pas la fenêtre active."
  (when-let* ((src patsos-filetree--source)
			  ((and patsos-filetree-follow-file (buffer-live-p src)))
			  (file (buffer-file-name src))
			  (buf (patsos-filetree--buffer)))
	(let ((changed (or force (not (equal file patsos-filetree--last-file))))
		  (in-panel (eq (selected-window) (patsos-filetree--window))))
	  (when changed
		(setq patsos-filetree--last-file file)
		(when (and patsos-filetree-auto-reveal (not in-panel))
		  (patsos-filetree-reveal file)))
	  (let ((pos (patsos-filetree--update-highlight)))
		(when (and pos changed (not in-panel))
		  (with-current-buffer buf
			(goto-char pos)
			(when-let* ((win (get-buffer-window buf)))
			  (set-window-point win pos)
			  (patsos-filetree--reveal win))))))))

(defun patsos-filetree-reveal (&optional file)
  "Déplie les dossiers menant à FILE (par défaut le fichier courant) et s'y place."
  (interactive)
  (let* ((file (expand-file-name
				(or file
					(and (buffer-live-p patsos-filetree--source)
						 (buffer-file-name patsos-filetree--source))
					(user-error "Pas de fichier à révéler"))))
		 (root patsos-filetree--root))
	(when (and root (string-prefix-p root file) (patsos-filetree--buffer))
	  (with-current-buffer (patsos-filetree--buffer)
		(patsos-filetree--with-speedbar
		  (let ((dir (directory-file-name root))
				(parts (split-string
						(file-name-directory (file-relative-name file root))
						"/" t)))
			(dolist (p parts)
			  (setq dir (concat dir "/" p))
			  (patsos-filetree--expand-path dir))))
		(patsos-filetree--prettify)
		(patsos-filetree--update-highlight)
		(patsos-filetree--update-symbols t)
		(when-let* ((pos (patsos-filetree--find-line file)))
		  (goto-char pos)
		  (when-let* ((win (get-buffer-window (current-buffer))))
			(set-window-point win pos)
			(patsos-filetree--reveal win)))))))

;;;; Symboles sous le fichier courant

(defun patsos-filetree--source-file ()
  "Fichier du buffer source, ou nil."
  (and (buffer-live-p patsos-filetree--source)
	   (buffer-file-name patsos-filetree--source)))

(defun patsos-filetree--toggle-collapsed (key)
  "Plie / déplie le noeud de symboles KEY."
  (if (gethash key patsos-filetree--sym-collapsed)
	  (remhash key patsos-filetree--sym-collapsed)
	(puthash key t patsos-filetree--sym-collapsed)))

(defun patsos-filetree--remove-symbol-lines ()
  "Supprime toutes les lignes de symboles du panneau (buffer courant)."
  (let ((inhibit-read-only t)
		(inhibit-modification-hooks t))
	(save-excursion
	  (goto-char (point-min))
	  (while (not (eobp))
		(if (get-text-property (point) 'patsos-filetree-symbol)
			(delete-region (line-beginning-position)
						   (min (point-max) (1+ (line-end-position))))
		  (forward-line 1))))))

(defun patsos-filetree--insert-symbols (entries depth file)
  "Insère à la position courante les lignes de ENTRIES.
DEPTH est la profondeur du fichier qui les porte.  Les lignes suivent le
format des lignes de tags de speedbar (`N:  > nom') : speedbar les supprime
donc lui-même quand on replie le dossier du fichier."
  (unless (bolp) (insert "\n"))
  (let ((skip nil))
	(dolist (e entries)
	  (let ((d (plist-get e :depth)))
		(when (and skip (<= d skip)) (setq skip nil))
		(unless skip
		  (let* ((branch (plist-get e :branch))
				 (collapsed (and branch
								 (gethash (cons file (plist-get e :path))
										  patsos-filetree--sym-collapsed)))
				 (ldepth (+ depth 1 d))
				 (name (or (plist-get e :label) (plist-get e :name)))
				 (glyph (if branch
							(propertize
							 (alist-get (if collapsed 'closed 'open)
										patsos-filetree-icons)
							 'face 'patsos-filetree-arrow)
						  (patsos-outline-kind-icon (plist-get e :kind))))
				 (display (concat (make-string (* 2 ldepth) ?\s) glyph " "))
				 (prefix (format "%d:%s> " ldepth (make-string ldepth ?\s))))
			(insert (propertize
					 (concat prefix
							 (propertize name
										 'face (when branch 'patsos-outline-heading)
										 'mouse-face 'patsos-filetree-mouse))
					 'patsos-filetree-symbol e
					 'patsos-filetree-file file
					 'patsos-display display)
					"\n")
			(when collapsed (setq skip d))))))))

(defun patsos-filetree--find-symbol-line (pred)
  "Début de la première ligne de symbole dont l'entrée satisfait PRED, ou nil."
  (save-excursion
	(goto-char (point-min))
	(catch 'found
	  (while (not (eobp))
		(let ((e (get-text-property (point) 'patsos-filetree-symbol)))
		  (when (and e (funcall pred e))
			(throw 'found (point))))
		(forward-line 1)))))

(defun patsos-filetree--update-symbols (&optional force)
  "Affiche sous le fichier courant la liste de ses symboles.
Ne refait le travail que si le fichier ou son contenu a changé, ou si FORCE."
  (when-let* ((buf (patsos-filetree--buffer)))
	(let* ((src patsos-filetree--source)
		   (file (patsos-filetree--source-file))
		   (file (and file (expand-file-name file)))
		   (enabled (and file patsos-filetree-show-symbols
						 (fboundp 'patsos-outline-symbols)))
		   (visible (and file (with-current-buffer buf
								(patsos-filetree--find-line file))))
		   (state (and enabled
					   (list src (buffer-chars-modified-tick src) (and visible t)))))
	  (when (or force (not (equal state patsos-filetree--sym-state)))
		(setq patsos-filetree--sym-state state)
		(with-current-buffer buf
		  (let* ((inhibit-read-only t)
				 (inhibit-modification-hooks t)
				 (modified (buffer-modified-p))
				 (win (get-buffer-window buf))
				 (cur (patsos-filetree--symbol-at-point))
				 (key (and cur (plist-get cur :path)))
				 (mark (copy-marker (if win (window-point win) (point)) t)))
			(patsos-filetree--remove-symbol-lines)
			(setq patsos-filetree--symbols nil)
			(when (and enabled visible
					   (not (gethash (cons file 'file)
									 patsos-filetree--sym-collapsed)))
			  (let* ((fpos (patsos-filetree--find-line file))
					 (entries (and fpos (patsos-outline-symbols src))))
				(when entries
				  (setq patsos-filetree--symbols entries)
				  (save-excursion
					(goto-char fpos)
					(let ((fd (if (looking-at "\\([0-9]+\\):")
								  (string-to-number (match-string 1))
								0)))
					  (forward-line 1)
					  (patsos-filetree--insert-symbols entries fd file))))))
			(patsos-filetree--prettify)
			(patsos-filetree--update-highlight)
			(goto-char mark)
			(when-let* ((lpos (and key
								   (patsos-filetree--find-symbol-line
									(lambda (e) (equal (plist-get e :path) key))))))
			  (goto-char lpos))
			(when win (set-window-point win (point)))
			(set-marker mark nil)
			(set-buffer-modified-p modified)))))))

(defun patsos-filetree--follow-symbol ()
  "Surligne le symbole sous le curseur de la source, et y amène le panneau.
Le point du panneau ne bouge que si le symbole change et que le panneau
n'est pas la fenêtre active."
  (when-let* ((buf (patsos-filetree--buffer)))
	(with-current-buffer buf
	  (let* ((src patsos-filetree--source)
			 (swin (and (buffer-live-p src) (get-buffer-window src)))
			 (pt (and (buffer-live-p src)
					  (if swin (window-point swin) (with-current-buffer src (point)))))
			 (best nil))
		(when (and pt patsos-filetree-follow-file)
		  (dolist (e patsos-filetree--symbols)
			(let ((p (plist-get e :pos)))
			  (when (and p (<= p pt)
						 (or (null best) (>= p (plist-get best :pos))))
				(setq best e)))))
		(let ((lpos (and best (patsos-filetree--find-symbol-line
							   (lambda (e) (eq e best))))))
		  (if (not lpos)
			  (when (overlayp patsos-filetree--sym-overlay)
				(delete-overlay patsos-filetree--sym-overlay))
			(unless (overlayp patsos-filetree--sym-overlay)
			  (setq patsos-filetree--sym-overlay (make-overlay lpos lpos))
			  (overlay-put patsos-filetree--sym-overlay
						   'face 'patsos-filetree-current-symbol)
			  (overlay-put patsos-filetree--sym-overlay 'priority 20))
			(save-excursion
			  (goto-char lpos)
			  (move-overlay patsos-filetree--sym-overlay
							(line-beginning-position)
							(min (point-max) (1+ (line-end-position)))))
			(when (and (not (eq best patsos-filetree--last-symbol))
					   (not (eq (selected-window) (patsos-filetree--window))))
			  (goto-char lpos)
			  (when-let* ((pw (get-buffer-window buf)))
				(set-window-point pw lpos)
				(patsos-filetree--reveal pw))))
		  (setq patsos-filetree--last-symbol best))))))

(defun patsos-filetree--visit-symbol (entry keep-focus)
  "Va au symbole ENTRY dans le buffer source.
Si KEEP-FOCUS, redonne ensuite le focus au panneau."
  (let ((pos (plist-get entry :pos))
		(src patsos-filetree--source)
		(origin (selected-window)))
	(when (and pos (buffer-live-p src))
	  (when-let* ((win (or (let ((w (get-buffer-window src)))
							 (and w (not (window-parameter w 'window-side)) w))
						   (patsos-filetree--target-window))))
		(select-window win)
		(unless (eq (window-buffer win) src)
		  (switch-to-buffer src))
		(goto-char pos)
		(when (and (derived-mode-p 'org-mode) (fboundp 'org-reveal))
		  (org-reveal))
		(ignore-errors (recenter))
		(ignore-errors (pulse-momentary-highlight-one-line (point)))
		(when keep-focus (select-window origin))))))

(defun patsos-filetree-toggle-symbols ()
  "Affiche / cache les symboles sous le fichier courant."
  (interactive)
  (setq patsos-filetree-show-symbols (not patsos-filetree-show-symbols))
  (patsos-filetree--update-symbols t)
  (message "Symboles dans l'arbre : %s" (if patsos-filetree-show-symbols "oui" "non")))

;;;; Navigation

(defun patsos-filetree--target-window ()
  "Fenêtre où ouvrir les fichiers (jamais une fenêtre latérale)."
  (or (and (buffer-live-p patsos-filetree--source)
		   (let ((w (get-buffer-window patsos-filetree--source)))
			 (and w (not (window-parameter w 'window-side)) w)))
	  (cl-find-if (lambda (w)
					(and (not (window-parameter w 'window-side))
						 (not (window-dedicated-p w))))
				  (window-list nil 'no-minibuf))))

(defun patsos-filetree--visit (file keep-focus)
  "Ouvre FILE dans la fenêtre d'édition.  Si KEEP-FOCUS, reste dans le panneau."
  (let ((origin (selected-window))
		(win (patsos-filetree--target-window)))
	(when win
	  (select-window win)
	  (find-file file)
	  (setq patsos-filetree--source (current-buffer)
			patsos-filetree--last-file (buffer-file-name))
	  (patsos-filetree--update-highlight)
	  (patsos-filetree--update-symbols)
	  (patsos-filetree--follow-symbol)
	  (when keep-focus (select-window origin)))))

(defun patsos-filetree-toggle-fold ()
  "Plie / déplie l'élément sous le point : dossier, fichier courant ou symbole."
  (interactive)
  (if-let* ((sym (patsos-filetree--symbol-at-point)))
	  (when (plist-get sym :branch)
		(patsos-filetree--toggle-collapsed
		 (cons (get-text-property (line-beginning-position) 'patsos-filetree-file)
			   (plist-get sym :path)))
		(patsos-filetree--update-symbols t))
	(let ((f (patsos-filetree--file-at-point))
		  (cur (patsos-filetree--source-file)))
	  (cond
	   ((and f (file-directory-p f))
		(patsos-filetree--with-speedbar
		  (speedbar-toggle-line-expansion))
		(patsos-filetree--prettify)
		(patsos-filetree--update-highlight)
		(patsos-filetree--update-symbols t))
	   ((and f cur (equal f (expand-file-name cur)))
		(patsos-filetree--toggle-collapsed (cons f 'file))
		(patsos-filetree--update-symbols t))))))

(defun patsos-filetree-goto ()
  "Ouvre le fichier ou saute au symbole sous le point.
Sur un dossier ou un noeud de symboles, plie / déplie."
  (interactive)
  (if-let* ((sym (patsos-filetree--symbol-at-point)))
	  (if (plist-get sym :branch)
		  (patsos-filetree-toggle-fold)
		(patsos-filetree--visit-symbol sym nil))
	(let ((f (patsos-filetree--file-at-point)))
	  (cond ((null f))
			((file-directory-p f) (patsos-filetree-toggle-fold))
			(t (patsos-filetree--visit f nil))))))

(defun patsos-filetree-preview ()
  "Montre le fichier ou le symbole sous le point sans quitter le panneau."
  (interactive)
  (if-let* ((sym (patsos-filetree--symbol-at-point)))
	  (unless (plist-get sym :branch)
		(patsos-filetree--visit-symbol sym t))
	(let ((f (patsos-filetree--file-at-point)))
	  (when (and f (not (file-directory-p f)))
		(patsos-filetree--visit f t)))))

(defun patsos-filetree-mouse-goto (event)
  "Ouvre l'élément cliqué (EVENT)."
  (interactive "e")
  (mouse-set-point event)
  (patsos-filetree-goto))

(defun patsos-filetree-choose-root (dir)
  "Prend DIR comme racine de l'arbre (et la verrouille)."
  (interactive (list (read-directory-name "Racine : " patsos-filetree--root nil t)))
  (patsos-filetree--set-root dir t))

(defun patsos-filetree-parent-root ()
  "Prend le dossier parent comme racine (et la verrouille)."
  (interactive)
  (patsos-filetree--set-root
   (file-name-directory (directory-file-name patsos-filetree--root)) t))

(defun patsos-filetree-reset-root ()
  "Revient à la racine du projet courant, qui suit de nouveau le buffer."
  (interactive)
  (setq patsos-filetree--root-locked nil)
  (patsos-filetree--set-root
   (funcall patsos-filetree-root-function
			(if (buffer-live-p patsos-filetree--source)
				patsos-filetree--source
			  (current-buffer)))))

(defun patsos-filetree-toggle-hidden ()
  "Affiche / cache les fichiers cachés."
  (interactive)
  (setq patsos-filetree-show-hidden (not patsos-filetree-show-hidden))
  (patsos-filetree-refresh)
  (message "Fichiers cachés : %s" (if patsos-filetree-show-hidden "oui" "non")))

;;;; Mode-line

(defun patsos-filetree--modeline ()
  "Contenu du mode-line du panneau.
Avec `patsos-filetree-match-modeline-height', réserve la même hauteur en
pixels que le mode-line de la fenêtre source."
  (condition-case nil
	  (let* ((own (get-buffer-window (current-buffer)))
			 (ref (or (and (buffer-live-p patsos-filetree--source)
						   (let ((w (get-buffer-window patsos-filetree--source)))
							 (and w (not (window-parameter w 'window-side)) w)))
					  (cl-find-if (lambda (w)
									(and (not (eq w own))
										 (not (window-parameter w 'window-side))))
								  (window-list nil 'no-minibuf))))
			 (h (and patsos-filetree-match-modeline-height
					 (display-graphic-p)
					 ref (not (eq ref own))
					 (window-mode-line-height ref))))
		;; Un entier seul = nombre de lignes de texte ; `(N)' = N pixels.
		;; Borne de sécurité : jamais plus de 4 lignes de texte.
		(if (and (integerp h) (> h 0))
			(list (propertize
				   " " 'display
				   `(space :width 1
						   :height (,(min h (* 4 (frame-char-height))))
						   :ascent center))
				  "Files")
		  " Files"))
	(error " Files")))

;;;; Buffer et touches

(defvar patsos-filetree-key-map
  (let ((m (make-sparse-keymap)))
	(define-key m (kbd "RET") #'patsos-filetree-goto)
	(define-key m (kbd "<mouse-1>") #'patsos-filetree-mouse-goto)
	;; dframe déclare tout texte à `mouse-face' comme un lien : Emacs convertit
	;; alors mouse-1 en mouse-2, qui doit donc faire la même chose.
	(define-key m (kbd "<mouse-2>") #'patsos-filetree-mouse-goto)
	(define-key m (kbd "TAB") #'patsos-filetree-toggle-fold)
	(define-key m (kbd "o") #'patsos-filetree-preview)
	(define-key m (kbd "r") #'patsos-filetree-reveal)
	(define-key m (kbd "c") #'patsos-filetree-choose-root)
	(define-key m (kbd "^") #'patsos-filetree-parent-root)
	(define-key m (kbd ".") #'patsos-filetree-reset-root)
	(define-key m (kbd "H") #'patsos-filetree-toggle-hidden)
	(define-key m (kbd "s") #'patsos-filetree-toggle-symbols)
	(define-key m (kbd "g") #'patsos-filetree-refresh)
	(define-key m (kbd "n") #'next-line)
	(define-key m (kbd "p") #'previous-line)
	(define-key m (kbd "q") #'patsos-filetree-close)
	m)
  "Touches du panneau, prioritaires sur celles de speedbar.")

(defun patsos-filetree--install-keys ()
  "Compose nos touches avec la keymap que speedbar vient d'installer.
Accroché à `speedbar-reconfigure-keymaps-hook' : speedbar remplace sa keymap
à chaque mise à jour, il faut donc la recomposer."
  (when-let* ((buf (patsos-filetree--buffer)))
	(with-current-buffer buf
	  (unless (eq (current-local-map) patsos-filetree--composed)
		(setq patsos-filetree--composed
			  (make-composed-keymap patsos-filetree-key-map (current-local-map)))
		(use-local-map patsos-filetree--composed)))))

(defvar-local patsos-filetree--prettify-timer nil
  "Timer qui rejoue `patsos-filetree--prettify' après une modification externe.")

(defun patsos-filetree--after-change (&rest _)
  "Replanifie l'affichage si speedbar a modifié l'arbre de lui-même."
  (unless (timerp patsos-filetree--prettify-timer)
	(setq patsos-filetree--prettify-timer
		  (run-with-idle-timer
		   0.05 nil
		   (lambda (buf)
			 (when (buffer-live-p buf)
			   (with-current-buffer buf
				 (setq patsos-filetree--prettify-timer nil)
				 (patsos-filetree--prettify)
				 (patsos-filetree--update-highlight))))
		   (current-buffer)))))

(defun patsos-filetree--setup-buffer ()
  "Réglages du buffer du panneau (à appeler après `speedbar-mode')."
  (kill-local-variable 'frame-title-format)
  (setq-local truncate-lines t
			  cursor-type nil
			  scroll-conservatively 101
			  auto-hscroll-mode nil
			  mode-line-format '(:eval (patsos-filetree--modeline)))
  (text-scale-set patsos-filetree-text-scale)
  (add-hook 'after-change-functions #'patsos-filetree--after-change nil t)
  (hl-line-mode 1))

;;;; Suivi automatique

(defun patsos-filetree--tick ()
  "Appelé quand Emacs est inactif : suit le buffer courant."
  (cond
   ((not (patsos-filetree--window))
	(patsos-filetree--stop-timer))
   ((eq (selected-window) (patsos-filetree--window)) nil)
   (t
	(with-demoted-errors "patsos-filetree: %S"
	  (let ((buf (window-buffer (selected-window))))
		(when (patsos-filetree--source-candidate-p buf)
		  (setq patsos-filetree--source buf)
		  (unless patsos-filetree--root-locked
			(let ((root (funcall patsos-filetree-root-function buf)))
			  (unless (equal root patsos-filetree--root)
				(setq patsos-filetree--root root
					  patsos-filetree--saved-expanded nil)
				(patsos-filetree-refresh t))))
		  (patsos-filetree--follow)
		  (patsos-filetree--update-symbols)
		  (patsos-filetree--follow-symbol)))))))

(defun patsos-filetree--start-timer ()
  "Démarre le timer de suivi."
  (patsos-filetree--stop-timer)
  (setq patsos-filetree--timer
		(run-with-idle-timer patsos-filetree-idle-delay t #'patsos-filetree--tick)))

(defun patsos-filetree--stop-timer ()
  "Arrête le timer de suivi."
  (when (timerp patsos-filetree--timer)
	(cancel-timer patsos-filetree--timer))
  (setq patsos-filetree--timer nil))

;;;; Ouverture / fermeture

(defun patsos-filetree--display-side-window (buf)
  "Affiche BUF dans une fenêtre latérale à soi.  Retourne la fenêtre."
  (display-buffer-in-side-window
   buf `((side . ,patsos-filetree-side)
		 (slot . 0)
		 (window-width . ,(patsos-filetree--width-columns))
		 (preserve-size . (t . nil))
		 (dedicated . t)
		 (window-parameters . ((no-delete-other-windows . t))))))

;;;###autoload
(defun patsos-filetree-open ()
  "Ouvre le panneau de fichiers pour le buffer courant."
  (interactive)
  (let ((src (current-buffer))
		(buf (get-buffer-create patsos-filetree-buffer-name)))
	(when (patsos-filetree--source-candidate-p src)
	  (setq patsos-filetree--source src))
	(unless patsos-filetree--root-locked
	  (setq patsos-filetree--root
			(funcall patsos-filetree-root-function
					 (if (patsos-filetree--source-candidate-p src) src (current-buffer)))))
	(with-current-buffer buf
	  (unless (eq major-mode 'speedbar-mode)
		(speedbar-mode)
		(patsos-filetree--setup-buffer))
	  (text-scale-set patsos-filetree-text-scale))
	(setq speedbar-buffer buf)
	(add-hook 'speedbar-reconfigure-keymaps-hook #'patsos-filetree--install-keys)
	(funcall patsos-filetree-display-function buf)
	(patsos-filetree-refresh)
	(patsos-filetree--start-timer)))

(defun patsos-filetree-hide ()
  "Libère le panneau sans toucher à sa fenêtre.
Mémorise les dossiers dépliés, tue le buffer et arrête le suivi.  La fenêtre
ne doit plus afficher le buffer (sinon Emacs la fermerait)."
  (when-let* ((buf (patsos-filetree--buffer)))
	(setq patsos-filetree--saved-expanded (patsos-filetree--expanded-dirs))
	(when (eq speedbar-buffer buf)
	  (setq speedbar-buffer nil))
	(kill-buffer buf))
  (remove-hook 'speedbar-reconfigure-keymaps-hook #'patsos-filetree--install-keys)
  (patsos-filetree--stop-timer))

(defun patsos-filetree-close ()
  "Ferme le panneau, en mémorisant les dossiers dépliés."
  (interactive)
  (run-hooks 'patsos-filetree-close-hook)
  (when-let* ((win (patsos-filetree--window)))
	(delete-window win))
  (patsos-filetree-hide))

;;;###autoload
(defun patsos-filetree-toggle ()
  "Ouvre ou ferme le panneau de fichiers."
  (interactive)
  (if (patsos-filetree--window)
	  (patsos-filetree-close)
	(patsos-filetree-open)))

;; Exemple de raccourci (à adapter à ta config) :
(global-set-key (kbd "<f7>") #'patsos-filetree-toggle)

(provide 'patsos-filetree)
;;; patsos-filetree.el ends here
