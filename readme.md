# one-time: install the dependencies

python3 -m pip install -r requirements.txt

# start the server

python3 -m uvicorn api:app --reload
