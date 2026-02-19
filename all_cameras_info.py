from concurrent.futures import ThreadPoolExecutor
import requests, json

ips = open("ips.txt").read().splitlines()

def fetch(ip):
    try:
        r = requests.get(f"http://{ip}:5000/analytic/details", timeout=5)
        return ip, r.json()
    except Exception as e:
        return ip, {"error": str(e)}

results = {}
with ThreadPoolExecutor(max_workers=20) as executor:
    for ip, data in executor.map(fetch, ips):
        results[ip] = data

with open("analytic_details_all_ips.json", "w") as f:
    json.dump(results, f, indent=4)

