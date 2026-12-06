;;; patsos-outline.el --- Panneau Outline façon VS Code -*- lexical-binding: t; coding: utf-8; -*-

;;; Commentary:

;; Panneau latéral qui liste les symboles du buffer courant (classes,
;; fonctions, variables...) sous forme d'arbre, comme le volet "Outline"
;; de VS Code.
;;
;; Source des symboles : imenu.  Du coup :
;;   - avec eglot, c'est le serveur LSP (documentSymbol) qui fournit
;;     classes / méthodes / variables, hiérarchie comprise ;
;;   - avec tree-sitter (Emacs 29+), c'est l'imenu treesit du mode ;
;;   - sinon, ce sont les regexps imenu du mode majeur.
;;
;; Commandes :
;;   `patsos-outline-toggle'  ouvre / ferme le panneau
;;
;; Touches dans le panneau :
;;   RET / clic   aller au symbole      o      aperçu (garde le focus ici)
;;   TAB          plier / déplier       n / p  ligne suivante / précédente
;;   g            rafraîchir            q      fermer
;;
;; Le panneau se rafraîchit tout seul quand le buffer change, et suit le
;; curseur (le symbole courant est surligné).

;;; Code:

(require 'imenu)
(require 'cl-lib)
(require 'subr-x)
(require 'pulse)

;;;; Options

(defgroup patsos-outline nil
  "Panneau Outline façon VS Code."
  :group 'convenience
  :prefix "patsos-outline-")

(defcustom patsos-outline-side 'right
  "Côté de la fenêtre où afficher le panneau."
  :type '(choice (const left) (const right))
  :group 'patsos-outline)

(defcustom patsos-outline-width 36
  "Largeur par défaut du panneau.
Un entier est un nombre de colonnes.  Un flottant entre 0 et 1 est une
fraction de la largeur du cadre (0.2 = 20 %)."
  :type '(choice (integer :tag "Colonnes")
				 (float :tag "Fraction du cadre"))
  :group 'patsos-outline)

(defcustom patsos-outline-text-scale 0
  "Échelle du texte dans le panneau (comme `text-scale-adjust').
0 = même taille que le reste, -1 = un cran plus petit, etc."
  :type 'integer
  :group 'patsos-outline)

(defcustom patsos-outline-match-modeline-height t
  "Si non-nil, le mode-line du panneau a la même hauteur que celui de la source.
La hauteur est lue sur la fenêtre source (en pixels), donc ça suit
`doom-modeline-height' sans en dépendre, et ça marche aussi sans doom-modeline."
  :type 'boolean
  :group 'patsos-outline)

(defcustom patsos-outline-guess-kind t
  "Si non-nil, devine le type (fonction, classe, variable) d'après le source.
Utile quand imenu ne donne aucune catégorie, comme avec eglot en C."
  :type 'boolean
  :group 'patsos-outline)

(defcustom patsos-outline-idle-delay 0.5
  "Délai d'inactivité (secondes) avant rafraîchissement automatique."
  :type 'number
  :group 'patsos-outline)

(defcustom patsos-outline-follow-cursor t
  "Si non-nil, surligne dans le panneau le symbole sous le curseur."
  :type 'boolean
  :group 'patsos-outline)

(defcustom patsos-outline-display-function
  #'patsos-outline--display-side-window
  "Fonction qui affiche le buffer du panneau et retourne sa fenêtre.
Elle reçoit le buffer.  Par défaut le panneau a sa propre fenêtre latérale ;
`patsos-sidebar' la remplace pour partager une fenêtre avec l'arbre."
  :type 'function
  :group 'patsos-outline)

(defcustom patsos-outline-close-hook nil
  "Fonctions appelées juste avant la fermeture du panneau."
  :type 'hook
  :group 'patsos-outline)

(defcustom patsos-outline-icons
  '((class    . "\u25C6")
	(function . "\u0192")
	(variable . "\u25AA")
	(nil      . "\u2022"))
  "Icônes par type de symbole."
  :type '(alist :key-type symbol :value-type string)
  :group 'patsos-outline)

(defcustom patsos-outline-default-kind 'function
  "Type des entrées imenu sans catégorie dans les modes de programmation.
Par convention imenu, ce sont les fonctions de premier niveau
\(`int main()', `bool foo();', `def bar():'...).  Mettre nil pour
garder l'icône neutre."
  :type '(choice (const function) (const class) (const variable) (const nil))
  :group 'patsos-outline)

(defvar patsos-outline--default-kind nil
  "Type appliqué aux feuilles sans catégorie pendant l'indexation.")

;;;; Faces

(defface patsos-outline-title
  '((t :inherit font-lock-comment-face :weight bold))
  "Face du titre du panneau."
  :group 'patsos-outline)

(defface patsos-outline-heading
  '((t :inherit font-lock-keyword-face :weight bold))
  "Face des catégories / noeuds dépliables."
  :group 'patsos-outline)

(defface patsos-outline-mouse
  '((t :inherit hl-line))
  "Face de la ligne survolée par la souris."
  :group 'patsos-outline)

(defface patsos-outline-class
  '((t :inherit font-lock-type-face))
  "Face des classes."
  :group 'patsos-outline)

(defface patsos-outline-function
  '((t :inherit font-lock-function-name-face))
  "Face des fonctions."
  :group 'patsos-outline)

(defface patsos-outline-variable
  '((t :inherit font-lock-variable-name-face))
  "Face des variables."
  :group 'patsos-outline)

(defface patsos-outline-current
  '((t :inherit hl-line :weight bold))
  "Face de la ligne du symbole sous le curseur."
  :group 'patsos-outline)

;;;; État interne

(defconst patsos-outline-buffer-name "*Outline*"
  "Nom du buffer du panneau.")

(defvar patsos-outline--source nil
  "Buffer dont on affiche les symboles.")

(defvar patsos-outline--last-state nil
  "Dernier état (BUFFER . TICK) rendu, pour éviter les rafraîchissements inutiles.")

(defvar patsos-outline--timer nil
  "Timer de rafraîchissement automatique.")

(defvar patsos-outline--collapsed (make-hash-table :test 'equal)
  "Noeuds repliés, clés (BUFFER . CHEMIN).")

(defvar-local patsos-outline--entries nil
  "Liste à plat des entrées affichées (dans le buffer du panneau).")

(defvar-local patsos-outline--overlay nil
  "Overlay qui marque le symbole courant dans le panneau.")

;;;; Extraction des symboles

(defun patsos-outline--kind (name)
  "Devine le type de symbole d'une catégorie imenu nommée NAME."
  (let ((case-fold-search t))
	(cond
	 ((string-match-p
	   "\\`\\(?:class\\|struct\\|union\\|interface\\|enum\\(?:s\\|erations?\\)?\\'\\|type\\|module\\|namespace\\|object\\|package\\)"
	   name)
	  'class)
	 ((string-match-p
	   "\\`\\(?:function\\|method\\|constructor\\|procedure\\|defun\\|macro\\|command\\)"
	   name)
	  'function)
	 ((string-match-p
	   "\\`\\(?:variable\\|var\\|constant\\|const\\|field\\|property\\|key\\|define\\|enummember\\)"
	   name)
	  'variable))))

(defun patsos-outline--label (name)
  "Nom affiché pour NAME, sans le suffixe ` (def)' ou ` (class)' de python-mode."
  (replace-regexp-in-string "[ \t]+(\\(?:def\\|class\\))\\'" "" name))

(defun patsos-outline--pos (item)
  "Position (entier) d'une feuille imenu ITEM, ou nil."
  (let ((p (cdr item)))
	(when (consp p) (setq p (car p)))
	(cond ((markerp p) (marker-position p))
		  ((integerp p) p))))

(defun patsos-outline--name-kind (name)
  "Type déduit du seul nom d'entrée NAME (convention de `python-mode')."
  (cond ((string-match-p "(def)\\'" name) 'function)
		((string-match-p "(class)\\'" name) 'class)
		((equal name "*class definition*") 'class)))

(defun patsos-outline--guess-kind (name pos)
  "Devine le type du symbole NAME défini vers POS, d'après le texte source.
Sert quand imenu ne fournit aucune catégorie (eglot en C, par exemple).
À appeler dans le buffer source.  Retourne `function', `class',
`variable' ou nil."
  (when (and patsos-outline-guess-kind (derived-mode-p 'prog-mode))
	(save-excursion
	  (save-match-data
		(goto-char pos)
		(when (re-search-forward (concat "\\_<" (regexp-quote name) "\\_>")
								 (min (point-max) (+ pos 2000)) t)
		  (let ((before (buffer-substring-no-properties
						 (line-beginning-position) (match-beginning 0)))
				(after (buffer-substring-no-properties
						(match-end 0) (min (point-max) (+ (match-end 0) 120)))))
			(cond
			 ;; `def foo', `fn foo', `(defun foo', `func foo'...
			 ((string-match-p
			   "\\_<\\(?:fn\\|def\\|func\\|function\\|fun\\|sub\\|defun\\|defmacro\\|defsubst\\|cl-defun\\|cl-defmacro\\|cl-defmethod\\|cl-defgeneric\\)[ \t]+\\'"
			   before)
			  'function)
			 ;; `class Foo', `struct Foo {', `namespace foo'...
			 ((string-match-p
			   "\\_<\\(?:class\\|struct\\|union\\|enum\\|interface\\|namespace\\|trait\\|impl\\|module\\|type\\)[ \t]+\\'"
			   before)
			  'class)
			 ;; `typedef ... Name;' et `} Name;'
			 ((string-match-p "\\_<typedef\\_>" before) 'class)
			 ((string-match-p "}[ \t]*\\'" before) 'class)
			 ;; `name (' : fonction
			 ((string-match-p "\\`[ \t\n]*(" after) 'function)
			 ;; `f = (x) => ...', `f = function', `f = lambda'
			 ((string-match-p
			   "\\`[ \t]*[:=][^;\n]*\\(?:=>\\|function\\_>\\|lambda\\_>\\)" after)
			  'function)
			 (t 'variable))))))))

(defun patsos-outline--flatten (alist depth kind path)
  "Aplatit l'index imenu ALIST en liste de plists.
DEPTH est la profondeur, KIND le type hérité, PATH la liste (inversée)
des noms parents."
  (cl-loop
   for item in alist
   when (and (consp item) (stringp (car item))
			 (not (equal (car item) "*Rescan*")))
   append
   (let* ((name (car item))
		  (p (cons name path)))
	 (if (imenu--subalist-p item)
		 (let ((k (or (patsos-outline--kind name) kind)))
		   (cons (list :depth depth :name name :label (patsos-outline--label name)
					   :kind k :path p :branch t)
				 (patsos-outline--flatten (cdr item) (1+ depth) k p)))
	   (let ((pos (patsos-outline--pos item)))
		 (when pos
		   (list (list :depth depth :name name
					   :label (patsos-outline--label name)
					   :kind (or kind
								 (patsos-outline--name-kind name)
								 (patsos-outline--guess-kind name pos)
								 patsos-outline--default-kind)
					   :path p :pos pos))))))))

(defun patsos-outline--index (buf)
  "Retourne la liste à plat des symboles de BUF."
  (with-current-buffer buf
	(condition-case nil
		(let ((patsos-outline--default-kind
			   (and (derived-mode-p 'prog-mode) patsos-outline-default-kind)))
		  (patsos-outline--flatten (imenu--make-index-alist t) 0 nil nil))
	  (error nil))))

;;;; Rendu

(defun patsos-outline--collapsed-p (buf entry)
  "Non-nil si ENTRY de BUF est repliée."
  (gethash (cons buf (plist-get entry :path)) patsos-outline--collapsed))

(defun patsos-outline--face (kind)
  "Face associée au type KIND."
  (pcase kind
	('class 'patsos-outline-class)
	('function 'patsos-outline-function)
	('variable 'patsos-outline-variable)
	(_ 'default)))

;;;; API publique (utilisée aussi par `patsos-filetree')

;;;###autoload
(defun patsos-outline-symbols (&optional buf)
  "Liste à plat des symboles de BUF (par défaut le buffer courant).
Chaque élément est une plist : :depth :name :kind :path :branch et, pour
les feuilles, :pos.  :kind vaut `function', `class', `variable' ou nil."
  (patsos-outline--index (or buf (current-buffer))))

(defun patsos-outline-kind-icon (kind)
  "Icône (chaîne avec sa face) du type de symbole KIND."
  (propertize (or (cdr (assq kind patsos-outline-icons)) "\u2022")
			  'face (patsos-outline--face kind)))

(defun patsos-outline--insert-entry (entry collapsed)
  "Insère la ligne de ENTRY ; COLLAPSED indique si le noeud est replié."
  (let* ((depth (plist-get entry :depth))
		 (name (or (plist-get entry :label) (plist-get entry :name)))
		 (kind (plist-get entry :kind))
		 (indent (make-string (* 2 depth) ?\s))
		 (text
		  (if (plist-get entry :branch)
			  (concat indent (if collapsed "\u25B8 " "\u25BE ")
					  (propertize name 'face 'patsos-outline-heading))
			(concat indent "  "
					(propertize (or (cdr (assq kind patsos-outline-icons)) "\u2022")
								'face (patsos-outline--face kind))
					" " name))))
	;; Le saut de ligne n'a PAS de mouse-face : sinon Emacs surligne
	;; toutes les lignes contiguës d'un seul bloc.
	(insert (propertize (concat " " text)
						'patsos-outline-entry entry
						'mouse-face 'patsos-outline-mouse)
			(propertize "\n" 'patsos-outline-entry entry))))

(defun patsos-outline--reveal (win)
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

(defun patsos-outline--redraw ()
  "Redessine le panneau à partir de `patsos-outline--entries'."
  (let* ((win (get-buffer-window (current-buffer)))
		 (line (line-number-at-pos (if win (window-point win) (point))))
		 (inhibit-read-only t)
		 (skip nil))
	(erase-buffer)
	(insert (propertize (format " %s\n"
								(if (buffer-live-p patsos-outline--source)
									(buffer-name patsos-outline--source)
								  "Outline"))
						'face 'patsos-outline-title))
	(if (null patsos-outline--entries)
		(insert (propertize " (aucun symbole)\n" 'face 'shadow))
	  (dolist (e patsos-outline--entries)
		(let ((d (plist-get e :depth)))
		  (when (and skip (<= d skip)) (setq skip nil))
		  (unless skip
			(let ((collapsed (and (plist-get e :branch)
								  (patsos-outline--collapsed-p
								   patsos-outline--source e))))
			  (patsos-outline--insert-entry e collapsed)
			  (when collapsed (setq skip d)))))))
	(goto-char (point-min))
	(forward-line (1- line))
	(when win
	  (set-window-point win (point))
	  (patsos-outline--reveal win))))

(defun patsos-outline--goto-entry (entry)
  "Place le point du panneau sur la ligne de ENTRY.  Retourne non-nil si trouvée."
  (let ((m (save-excursion
			 (goto-char (point-min))
			 (cl-loop until (eobp)
					  when (eq (get-text-property (point) 'patsos-outline-entry)
							   entry)
					  return (point)
					  do (forward-line 1)))))
	(when m
	  (goto-char m)
	  (when-let* ((win (get-buffer-window (current-buffer))))
		(set-window-point win m)
		(patsos-outline--reveal win))
	  t)))

(defun patsos-outline--mark-current-line ()
  "Marque la ligne du point (symbole courant) avec l'overlay du panneau.
`hl-line' ne se met à jour qu'après une commande : il ne verrait pas les
déplacements faits par le suivi automatique."
  (unless (overlayp patsos-outline--overlay)
	(setq patsos-outline--overlay (make-overlay 1 1))
	(overlay-put patsos-outline--overlay 'face 'patsos-outline-current)
	(overlay-put patsos-outline--overlay 'priority 10))
  (move-overlay patsos-outline--overlay
				(line-beginning-position)
				(min (point-max) (1+ (line-end-position)))))

(defun patsos-outline--follow ()
  "Surligne dans le panneau le symbole sous le curseur de la source."
  (when (and patsos-outline-follow-cursor
			 (buffer-live-p patsos-outline--source)
			 (get-buffer patsos-outline-buffer-name)
			 (not (eq (selected-window) (patsos-outline--window))))
	(let* ((src patsos-outline--source)
		   (swin (get-buffer-window src))
		   (pt (if swin (window-point swin) (with-current-buffer src (point))))
		   (best nil))
	  (with-current-buffer patsos-outline-buffer-name
		(dolist (e patsos-outline--entries)
		  (let ((p (plist-get e :pos)))
			(when (and p (<= p pt)
					   (or (null best) (>= p (plist-get best :pos))))
			  (setq best e))))
		(if (and best (patsos-outline--goto-entry best))
			(patsos-outline--mark-current-line)
		  (when (overlayp patsos-outline--overlay)
			(delete-overlay patsos-outline--overlay)))))))

;;;; Rafraîchissement

(defun patsos-outline-refresh (&optional buf)
  "Reconstruit le panneau pour BUF (par défaut le buffer source courant)."
  (interactive)
  (let ((src (or buf patsos-outline--source)))
	(when (buffer-live-p src)
	  (setq patsos-outline--source src
			patsos-outline--last-state (cons src (buffer-chars-modified-tick src)))
	  (let ((entries (patsos-outline--index src)))
		(with-current-buffer (get-buffer-create patsos-outline-buffer-name)
		  (unless (derived-mode-p 'patsos-outline-mode) (patsos-outline-mode))
		  (setq patsos-outline--entries entries)
		  (patsos-outline--redraw))
		(patsos-outline--follow)))))

(defun patsos-outline--source-candidate-p (buf)
  "Non-nil si BUF peut servir de source."
  (and (buffer-live-p buf)
	   (not (minibufferp buf))
	   (not (string= (buffer-name buf) patsos-outline-buffer-name))
	   (not (string-prefix-p " " (buffer-name buf)))
	   (with-current-buffer buf
		 (or buffer-file-name (derived-mode-p 'prog-mode)))))

(defun patsos-outline--tick ()
  "Appelé quand Emacs est inactif : met à jour le panneau si besoin."
  (cond
   ((not (patsos-outline--window))
	(patsos-outline--stop-timer))
   ((eq (selected-window) (patsos-outline--window)) nil)
   (t
	(with-demoted-errors "patsos-outline: %S"
	  (let ((buf (window-buffer (selected-window))))
		(when (patsos-outline--source-candidate-p buf)
		  (let ((state (cons buf (buffer-chars-modified-tick buf))))
			(if (equal state patsos-outline--last-state)
				(patsos-outline--follow)
			  (patsos-outline-refresh buf)))))))))

(defun patsos-outline--start-timer ()
  "Démarre le timer de rafraîchissement."
  (patsos-outline--stop-timer)
  (setq patsos-outline--timer
		(run-with-idle-timer patsos-outline-idle-delay t #'patsos-outline--tick)))

(defun patsos-outline--stop-timer ()
  "Arrête le timer de rafraîchissement."
  (when (timerp patsos-outline--timer)
	(cancel-timer patsos-outline--timer))
  (setq patsos-outline--timer nil))

;;;; Navigation

(defun patsos-outline--entry-at-point ()
  "Entrée de la ligne courante, ou nil."
  (get-text-property (line-beginning-position) 'patsos-outline-entry))

(defun patsos-outline--visit (entry keep-focus)
  "Va au symbole ENTRY dans le buffer source.
Si KEEP-FOCUS, redonne le focus au panneau ensuite."
  (let ((pos (plist-get entry :pos))
		(src patsos-outline--source)
		(origin (selected-window)))
	(when (and pos (buffer-live-p src))
	  (let ((win (or (get-buffer-window src) (display-buffer src))))
		(select-window win)
		(goto-char pos)
		(when (and (derived-mode-p 'org-mode) (fboundp 'org-reveal))
		  (org-reveal))
		(recenter)
		(pulse-momentary-highlight-one-line (point))
		(when keep-focus (select-window origin))))))

(defun patsos-outline-toggle-fold ()
  "Plie / déplie le noeud sous le point."
  (interactive)
  (let ((e (patsos-outline--entry-at-point)))
	(when (and e (plist-get e :branch))
	  (let ((key (cons patsos-outline--source (plist-get e :path))))
		(if (gethash key patsos-outline--collapsed)
			(remhash key patsos-outline--collapsed)
		  (puthash key t patsos-outline--collapsed)))
	  (patsos-outline--redraw)
	  (patsos-outline--goto-entry e))))

(defun patsos-outline-goto ()
  "Va au symbole sous le point (ou plie / déplie si c'est une catégorie)."
  (interactive)
  (let ((e (patsos-outline--entry-at-point)))
	(cond ((null e))
		  ((plist-get e :branch) (patsos-outline-toggle-fold))
		  (t (patsos-outline--visit e nil)))))

(defun patsos-outline-preview ()
  "Montre le symbole sous le point sans quitter le panneau."
  (interactive)
  (let ((e (patsos-outline--entry-at-point)))
	(when (and e (not (plist-get e :branch)))
	  (patsos-outline--visit e t))))

(defun patsos-outline-mouse-goto (event)
  "Va au symbole cliqué (EVENT)."
  (interactive "e")
  (mouse-set-point event)
  (patsos-outline-goto))

;;;; Mode majeur

(defun patsos-outline--modeline ()
  "Contenu du mode-line du panneau.
Avec `patsos-outline-match-modeline-height', réserve la même hauteur en
pixels que le mode-line d'une autre fenêtre (la source de préférence)."
  (condition-case nil
	  (let* ((own (get-buffer-window (current-buffer)))
			 (ref (or (and (buffer-live-p patsos-outline--source)
						   (get-buffer-window patsos-outline--source))
					  (cl-find-if (lambda (w) (not (eq w own)))
								  (window-list nil 'no-minibuf))))
			 (h (and patsos-outline-match-modeline-height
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
				  "Outline")
		  " Outline"))
	(error " Outline")))

(defun patsos-outline--apply-scale ()
  "Applique `patsos-outline-text-scale' au buffer courant (le panneau)."
  (text-scale-set patsos-outline-text-scale))

(defvar patsos-outline-mode-map
  (let ((m (make-sparse-keymap)))
	(define-key m (kbd "RET") #'patsos-outline-goto)
	(define-key m (kbd "<mouse-1>") #'patsos-outline-mouse-goto)
	(define-key m (kbd "TAB") #'patsos-outline-toggle-fold)
	(define-key m (kbd "o") #'patsos-outline-preview)
	(define-key m (kbd "n") #'next-line)
	(define-key m (kbd "p") #'previous-line)
	(define-key m (kbd "g") #'patsos-outline-refresh)
	(define-key m (kbd "q") #'patsos-outline-close)
	m)
  "Keymap de `patsos-outline-mode'.")

(define-derived-mode patsos-outline-mode special-mode "Outline"
  "Mode majeur du panneau Outline."
  (setq-local truncate-lines t
			  cursor-type nil
			  scroll-conservatively 101
			  mode-line-format '(:eval (patsos-outline--modeline)))
  (patsos-outline--apply-scale)
  (hl-line-mode 1))

;;;; Ouverture / fermeture

(defun patsos-outline--window ()
  "Fenêtre du panneau, ou nil."
  (get-buffer-window patsos-outline-buffer-name))

(defun patsos-outline--width-columns ()
  "Largeur du panneau en colonnes, d'après `patsos-outline-width'."
  (if (floatp patsos-outline-width)
	  (max 10 (round (* patsos-outline-width (frame-width))))
	patsos-outline-width))

(defun patsos-outline--display-side-window (buf)
  "Affiche BUF dans une fenêtre latérale à soi.  Retourne la fenêtre."
  (display-buffer-in-side-window
   buf `((side . ,patsos-outline-side)
		 (slot . 0)
		 (window-width . ,(patsos-outline--width-columns))
		 (preserve-size . (t . nil))
		 (dedicated . t)
		 (window-parameters . ((no-delete-other-windows . t))))))

;;;###autoload
(defun patsos-outline-open ()
  "Ouvre le panneau Outline pour le buffer courant."
  (interactive)
  (let ((src (current-buffer))
		(ob (get-buffer-create patsos-outline-buffer-name)))
	(when (patsos-outline--source-candidate-p src)
	  (setq patsos-outline--source src))
	(with-current-buffer ob
	  (unless (derived-mode-p 'patsos-outline-mode) (patsos-outline-mode))
	  (patsos-outline--apply-scale))
	(funcall patsos-outline-display-function ob)
	(patsos-outline-refresh)
	(patsos-outline--start-timer)))

(defun patsos-outline-close ()
  "Ferme le panneau Outline."
  (interactive)
  (run-hooks 'patsos-outline-close-hook)
  (when-let* ((win (patsos-outline--window)))
	(delete-window win))
  (patsos-outline--stop-timer))

;;;###autoload
(defun patsos-outline-toggle ()
  "Ouvre ou ferme le panneau Outline."
  (interactive)
  (if (patsos-outline--window)
	  (patsos-outline-close)
	(patsos-outline-open)))


;; Exemple de raccourci (à adapter à ta config) :
(global-set-key (kbd "<f8>") #'patsos-outline-toggle)

;; (setopt patsos-outline-width 0.15)   ; 20 % de la largeur du cadre
(setopt patsos-outline-width 20)
(setopt patsos-outline-text-scale -1) ;; ou 40 colonnes

(setq patsos-outline-icons
	  '((class    . "◆")
		(function . "ƒ")
		(variable . "▪")
		(nil      . "•")))

(provide 'patsos-outline)
;;; patsos-outline.el ends here
