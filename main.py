import tkinter as tk
from tkinter import messagebox, ttk
import mysql.connector
from datetime import date, timedelta

# --- Database Connection ---
def get_db_connection():
    return mysql.connector.connect(
        host="localhost", 
        user="root", 
        password="123456789", 
        database="HotelDB"
    )

# --- 1. Booking Function ---
def call_booking_procedure():
    u_id, r_id = u_entry.get(), r_entry.get()
    if not u_id or not r_id: 
        messagebox.showwarning("Input Error", "Please enter both IDs")
        return
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        in_date = date.today()
        out_date = date.today() + timedelta(days=2)
        # Stored Procedure call
        cursor.callproc('AddBooking', [int(u_id), int(r_id), in_date, out_date])
        conn.commit()
        messagebox.showinfo("Success", "Room Booked Successfully!")
        conn.close()
        u_entry.delete(0, tk.END); r_entry.delete(0, tk.END)
    except Exception as e: 
        messagebox.showerror("Error", f"Procedure Fail: {e}")

# --- 2. Room Search Function (Fixed Error 1054) ---
def search_rooms():
    search_win = tk.Toplevel(root)
    search_win.title("Available Rooms")
    search_win.geometry("500x350")
    
    # Generic Columns taake column name mismatch na ho
    cols = ('ID', 'Type', 'Price', 'Status')
    tree = ttk.Treeview(search_win, columns=cols, show='headings')
    for col in cols: tree.heading(col, text=col)
    tree.pack(expand=True, fill='both', padx=10, pady=10)

    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        # SELECT * use kiya hai taake 'price_per_night' wala error khatam ho jaye
        cursor.execute("SELECT * FROM Rooms WHERE status = 'available'")
        for row in cursor.fetchall(): 
            tree.insert("", "end", values=row)
        conn.close()
    except Exception as e: 
        messagebox.showerror("Error", f"Search fail: {e}")

# --- 3. View All Bookings (Fixed Guest Name Error) ---
def view_bookings():
    view_win = tk.Toplevel(root)
    view_win.title("All Bookings")
    view_win.geometry("800x400")
    
    cols = ('ID', 'Guest', 'Room', 'In', 'Out', 'Bill', 'Status')
    tree = ttk.Treeview(view_win, columns=cols, show='headings')
    for col in cols: tree.heading(col, text=col)
    tree.pack(expand=True, fill='both', padx=10, pady=10)
    
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        # View se sara data uthayen
        cursor.execute("SELECT * FROM BookingDetails")
        for row in cursor.fetchall(): 
            tree.insert("", "end", values=row)
        conn.close()
    except Exception as e: 
        messagebox.showerror("Database Error", f"View Error: {e}")

# --- 4. View Payments ---
def view_payments():
    pay_win = tk.Toplevel(root)
    pay_win.title("Payment Records")
    pay_win.geometry("500x300")
    cols = ('PayID', 'BookingID', 'Amount', 'Date', 'Method')
    tree = ttk.Treeview(pay_win, columns=cols, show='headings')
    for col in cols: tree.heading(col, text=col)
    tree.pack(expand=True, fill='both', padx=10, pady=10)
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM Payments")
        for row in cursor.fetchall(): 
            tree.insert("", "end", values=row)
        conn.close()
    except Exception as e: 
        messagebox.showerror("Error", e)

# --- UI Setup ---
root = tk.Tk()
root.title("Smart Hotel System - Pro")
root.geometry("450x650")
root.configure(bg="#f5f6fa")

tk.Label(root, text="🏨 Hotel Management Pro", font=("Arial", 18, "bold"), fg="#2f3640", bg="#f5f6fa").pack(pady=20)

# Booking Frame
f1 = tk.LabelFrame(root, text=" 📝 New Booking ", font=("Arial", 10, "bold"), padx=15, pady=15, bg="white")
f1.pack(padx=20, fill="x")

tk.Label(f1, text="User ID:", bg="white").grid(row=0, column=0, sticky="w")
u_entry = tk.Entry(f1, width=25); u_entry.grid(row=0, column=1, pady=5)

tk.Label(f1, text="Room ID:", bg="white").grid(row=1, column=0, sticky="w")
r_entry = tk.Entry(f1, width=25); r_entry.grid(row=1, column=1, pady=5)

tk.Button(f1, text="Confirm Booking", command=call_booking_procedure, 
          bg="#0097e6", fg="white", font=("Arial", 10, "bold"), width=20).grid(row=2, columnspan=2, pady=15)

# Action Buttons
btn_style = {"font": ("Arial", 10), "width": 30, "pady": 8}
tk.Button(root, text="🔍 Check Available Rooms", command=search_rooms, bg="#f1c40f", **btn_style).pack(pady=10)
tk.Button(root, text="📋 View All Bookings", command=view_bookings, bg="#4cd137", fg="white", **btn_style).pack(pady=10)
tk.Button(root, text="💰 View Payment History", command=view_payments, bg="#8c7ae6", fg="white", **btn_style).pack(pady=10)

tk.Label(root, text="DB Lab Project - 2026", font=("Arial", 8), fg="gray", bg="#f5f6fa").pack(side="bottom", pady=10)

root.mainloop()