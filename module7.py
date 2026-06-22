import tkinter as tk
from tkinter import ttk, messagebox
import mysql.connector

# ============================================================
# НАСТРОЙКИ ПОДКЛЮЧЕНИЯ — замени на свои
# ============================================================
DB_CONFIG = {
    "host":     "localhost",
    "user":     "root",
    "password": "1234",
    "database": "TimeTrack"
}

# ============================================================
# ГЛАВНОЕ ОКНО
# ============================================================
class TimeTrackApp:
    def __init__(self, root):
        self.root = root
        self.root.title("TimeTrack — Учёт рабочего времени")
        self.root.geometry("1100x650")
        self.root.resizable(True, True)
        self.root.configure(bg="#f5f5f5")

        self.conn = None
        self.sort_column = None
        self.sort_ascending = True
        self.all_rows = []      # все строки из БД
        self.shown_rows = []    # строки после фильтрации

        self._build_ui()
        self._connect()

    # --------------------------------------------------------
    # ПОСТРОЕНИЕ ИНТЕРФЕЙСА
    # --------------------------------------------------------
    def _build_ui(self):
        # --- Заголовок ---
        header = tk.Frame(self.root, bg="#2c3e50", height=50)
        header.pack(fill="x")
        tk.Label(
            header, text="TimeTrack — Аналитика рабочих смен",
            font=("Segoe UI", 14, "bold"), bg="#2c3e50", fg="white"
        ).pack(side="left", padx=16, pady=10)

        # --- Панель управления ---
        ctrl = tk.Frame(self.root, bg="#f5f5f5", pady=8)
        ctrl.pack(fill="x", padx=12)

        # Подключение
        conn_frame = tk.LabelFrame(ctrl, text="Подключение", bg="#f5f5f5", font=("Segoe UI", 9))
        conn_frame.pack(side="left", padx=(0, 12), pady=4)

        self.lbl_conn = tk.Label(conn_frame, text="● Нет соединения", fg="red",
                                 bg="#f5f5f5", font=("Segoe UI", 9))
        self.lbl_conn.pack(side="left", padx=8, pady=4)

        tk.Button(conn_frame, text="Подключиться", command=self._connect,
                  bg="#2980b9", fg="white", relief="flat",
                  font=("Segoe UI", 9), padx=8).pack(side="left", padx=4, pady=4)

        # Фильтр по сотруднику
        flt_frame = tk.LabelFrame(ctrl, text="Фильтр по сотруднику", bg="#f5f5f5", font=("Segoe UI", 9))
        flt_frame.pack(side="left", padx=(0, 12), pady=4)

        self.cmb_employee = ttk.Combobox(flt_frame, width=24, state="readonly",
                                          font=("Segoe UI", 9))
        self.cmb_employee.pack(side="left", padx=6, pady=4)

        tk.Button(flt_frame, text="Фильтровать", command=self._filter,
                  bg="#27ae60", fg="white", relief="flat",
                  font=("Segoe UI", 9), padx=8).pack(side="left", padx=2, pady=4)

        tk.Button(flt_frame, text="Показать все", command=self._show_all,
                  bg="#7f8c8d", fg="white", relief="flat",
                  font=("Segoe UI", 9), padx=8).pack(side="left", padx=2, pady=4)

        # Поиск
        srch_frame = tk.LabelFrame(ctrl, text="Поиск", bg="#f5f5f5", font=("Segoe UI", 9))
        srch_frame.pack(side="left", padx=(0, 12), pady=4)

        self.entry_search = tk.Entry(srch_frame, width=18, font=("Segoe UI", 9))
        self.entry_search.pack(side="left", padx=6, pady=4)
        self.entry_search.bind("<Return>", lambda e: self._search())

        tk.Button(srch_frame, text="Найти", command=self._search,
                  bg="#8e44ad", fg="white", relief="flat",
                  font=("Segoe UI", 9), padx=8).pack(side="left", padx=2, pady=4)

        tk.Button(srch_frame, text="Сбросить", command=self._clear_search,
                  bg="#7f8c8d", fg="white", relief="flat",
                  font=("Segoe UI", 9), padx=8).pack(side="left", padx=2, pady=4)

        # --- Таблица ---
        tbl_frame = tk.Frame(self.root, bg="#f5f5f5")
        tbl_frame.pack(fill="both", expand=True, padx=12, pady=(4, 4))

        columns = ("shift_id", "employee", "project", "shift_date",
                   "start_time", "end_time", "duration_hours", "total_amount")
        col_labels = {
            "shift_id":       "ID",
            "employee":       "Сотрудник",
            "project":        "Проект",
            "shift_date":     "Дата",
            "start_time":     "Начало",
            "end_time":       "Конец",
            "duration_hours": "Часов",
            "total_amount":   "Сумма (руб.)"
        }
        col_widths = {
            "shift_id": 45, "employee": 200, "project": 120,
            "shift_date": 90, "start_time": 65, "end_time": 65,
            "duration_hours": 65, "total_amount": 100
        }

        self.tree = ttk.Treeview(tbl_frame, columns=columns, show="headings",
                                  selectmode="browse")

        # Настраиваем стиль
        style = ttk.Style()
        style.configure("Treeview", font=("Segoe UI", 9), rowheight=24)
        style.configure("Treeview.Heading", font=("Segoe UI", 9, "bold"))

        for col in columns:
            self.tree.heading(col, text=col_labels[col],
                              command=lambda c=col: self._sort_by(c))
            self.tree.column(col, width=col_widths[col], anchor="center")

        # Цвета строк
        self.tree.tag_configure("odd",      background="#ffffff")
        self.tree.tag_configure("even",     background="#f0f4f8")
        self.tree.tag_configure("highlight", background="#fff176")  # подсветка поиска

        # Скроллбары
        vsb = ttk.Scrollbar(tbl_frame, orient="vertical",   command=self.tree.yview)
        hsb = ttk.Scrollbar(tbl_frame, orient="horizontal", command=self.tree.xview)
        self.tree.configure(yscrollcommand=vsb.set, xscrollcommand=hsb.set)

        vsb.pack(side="right",  fill="y")
        hsb.pack(side="bottom", fill="x")
        self.tree.pack(fill="both", expand=True)

        # --- Строка итогов ---
        footer = tk.Frame(self.root, bg="#ecf0f1", height=36, bd=1, relief="sunken")
        footer.pack(fill="x", padx=12, pady=(0, 8))

        tk.Label(footer, text="Итого:", font=("Segoe UI", 9, "bold"),
                 bg="#ecf0f1").pack(side="left", padx=12, pady=6)

        self.lbl_count = tk.Label(footer, text="Смен: 0",
                                   font=("Segoe UI", 9), bg="#ecf0f1")
        self.lbl_count.pack(side="left", padx=16, pady=6)

        self.lbl_total = tk.Label(footer, text="Сумма: 0.00 руб.",
                                   font=("Segoe UI", 9), bg="#ecf0f1")
        self.lbl_total.pack(side="left", padx=16, pady=6)

        self.lbl_sort = tk.Label(footer, text="",
                                  font=("Segoe UI", 9, "italic"), fg="#7f8c8d",
                                  bg="#ecf0f1")
        self.lbl_sort.pack(side="right", padx=12, pady=6)

    # --------------------------------------------------------
    # ПОДКЛЮЧЕНИЕ К БД
    # --------------------------------------------------------
    def _connect(self):
        try:
            if self.conn:
                try:
                    self.conn.close()
                except Exception:
                    pass
            self.conn = mysql.connector.connect(**DB_CONFIG)
            self.lbl_conn.config(text="● Подключено", fg="#27ae60")
            self._load_employees()
            self._load_data()
        except mysql.connector.Error as e:
            self.lbl_conn.config(text="● Нет соединения", fg="red")
            messagebox.showerror("Ошибка подключения",
                                 f"Не удалось подключиться к базе данных:\n{e}")

    # --------------------------------------------------------
    # ЗАГРУЗКА СОТРУДНИКОВ В КОМБОБОКС
    # --------------------------------------------------------
    def _load_employees(self):
        try:
            cur = self.conn.cursor()
            cur.execute("SELECT DISTINCT full_name FROM Employees ORDER BY full_name")
            names = ["Все сотрудники"] + [row[0] for row in cur.fetchall()]
            self.cmb_employee["values"] = names
            self.cmb_employee.current(0)
            cur.close()
        except mysql.connector.Error as e:
            messagebox.showerror("Ошибка", f"Не удалось загрузить сотрудников:\n{e}")

    # --------------------------------------------------------
    # ЗАГРУЗКА ДАННЫХ ИЗ БД
    # --------------------------------------------------------
    def _load_data(self, employee_filter=None):
        try:
            self.conn.ping(reconnect=True)
            cur = self.conn.cursor()

            query = """
                SELECT
                    s.shift_id,
                    e.full_name,
                    p.project_code,
                    s.shift_date,
                    s.start_time,
                    s.end_time,
                    s.duration_hours,
                    s.total_amount
                FROM Shifts s
                JOIN Employees e ON s.employee_id = e.employee_id
                JOIN Projects  p ON s.project_id  = p.project_id
            """
            params = []
            if employee_filter and employee_filter != "Все сотрудники":
                query += " WHERE e.full_name = %s"
                params.append(employee_filter)

            query += " ORDER BY s.shift_date, s.shift_id"

            cur.execute(query, params)
            self.all_rows = cur.fetchall()
            self.shown_rows = list(self.all_rows)
            cur.close()

            self._render_table(self.shown_rows)
        except mysql.connector.Error as e:
            messagebox.showerror("Ошибка запроса", f"Не удалось загрузить данные:\n{e}")

    # --------------------------------------------------------
    # ОТРИСОВКА ТАБЛИЦЫ
    # --------------------------------------------------------
    def _render_table(self, rows, highlight_text=None):
        # Очищаем
        for item in self.tree.get_children():
            self.tree.delete(item)

        total_amount = 0.0
        ht = highlight_text.lower() if highlight_text else None

        for i, row in enumerate(rows):
            values = list(row)

            # Форматируем поля
            values[3] = str(values[3])                                          # дата
            values[4] = str(values[4]).rsplit(":", 1)[0] if values[4] else ""  # время HH:MM
            values[5] = str(values[5]).rsplit(":", 1)[0] if values[5] else ""
            values[6] = f"{values[6]:.2f}" if values[6] is not None else "—"
            values[7] = f"{values[7]:,.2f}" if values[7] is not None else "—"

            tag = "even" if i % 2 == 0 else "odd"

            # Подсветка поиска
            if ht and any(ht in str(v).lower() for v in values):
                tag = "highlight"

            self.tree.insert("", "end", values=values, tags=(tag,))

            # Считаем итоги
            raw_amount = row[7]
            if raw_amount is not None:
                total_amount += float(raw_amount)

        # Обновляем строку итогов
        self.lbl_count.config(text=f"Смен: {len(rows)}")
        self.lbl_total.config(text=f"Сумма: {total_amount:,.2f} руб.")

    # --------------------------------------------------------
    # ФИЛЬТРАЦИЯ ПО СОТРУДНИКУ
    # --------------------------------------------------------
    def _filter(self):
        selected = self.cmb_employee.get()
        self._load_data(employee_filter=selected)
        self.entry_search.delete(0, "end")
        self.lbl_sort.config(text="")
        self.sort_column = None

    def _show_all(self):
        self.cmb_employee.current(0)
        self.entry_search.delete(0, "end")
        self.sort_column = None
        self.lbl_sort.config(text="")
        self._load_data()

    # --------------------------------------------------------
    # ПОИСК С ПОДСВЕТКОЙ
    # --------------------------------------------------------
    def _search(self):
        query = self.entry_search.get().strip()
        if not query:
            self._render_table(self.shown_rows)
            return
        self._render_table(self.shown_rows, highlight_text=query)

    def _clear_search(self):
        self.entry_search.delete(0, "end")
        self._render_table(self.shown_rows)

    # --------------------------------------------------------
    # СОРТИРОВКА ПО СТОЛБЦУ
    # --------------------------------------------------------
    def _sort_by(self, column):
        columns = ("shift_id", "employee", "project", "shift_date",
                   "start_time", "end_time", "duration_hours", "total_amount")
        col_index = columns.index(column)

        if self.sort_column == column:
            self.sort_ascending = not self.sort_ascending
        else:
            self.sort_column = column
            self.sort_ascending = True

        def sort_key(row):
            val = row[col_index]
            if val is None:
                return ""
            return val

        self.shown_rows.sort(key=sort_key, reverse=not self.sort_ascending)

        direction = "▲" if self.sort_ascending else "▼"
        self.lbl_sort.config(text=f"Сортировка: {column} {direction}")

        search_text = self.entry_search.get().strip() or None
        self._render_table(self.shown_rows, highlight_text=search_text)


# ============================================================
# ЗАПУСК
# ============================================================
if __name__ == "__main__":
    root = tk.Tk()
    app = TimeTrackApp(root)
    root.mainloop()