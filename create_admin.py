from getpass import getpass
from werkzeug.security import generate_password_hash
from db import execute

if __name__ == '__main__':
    username = input('Admin username: ').strip()
    email = input('Admin email: ').strip()
    password = getpass('Password (8–128 characters): ')
    if not (1 <= len(username) <= 50 and 3 <= len(email) <= 255 and '@' in email and 8 <= len(password) <= 128):
        raise SystemExit('Invalid account details.')
    if password != getpass('Confirm password: '):
        raise SystemExit('Passwords do not match.')
    execute('INSERT INTO users(username,email,password_hash,role) VALUES (%s,%s,%s,%s)', (username,email,generate_password_hash(password),'admin'))
    print('Admin created.')
