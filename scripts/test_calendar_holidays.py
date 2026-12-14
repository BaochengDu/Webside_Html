import unittest
import json
from datetime import date
from calendar_holidays import *

class Response:
    def __init__(self, req, payload):
        self.req, self.payload=req,payload
    def __enter__(self): return self
    def __exit__(self,*args): pass
    def geturl(self): return self.req.full_url
    def read(self,n): return json.dumps(self.payload).encode()[:n]

class TestFeed(unittest.TestCase):
    def test_window_and_china(self):
        d=build(date(2026,12,14),False)
        self.assertEqual(d["window"],{"from":"2026-12-14","untilExclusive":"2027-12-14"})
        self.assertEqual(set(d["years"]["2027"]),set(COUNTRIES))
        for rows in d["years"].values():
            for records in rows.values():
                self.assertEqual(len(records),len({tuple(v.values()) for v in records}))
                self.assertTrue(all("2026-12-14" <= v["date"] < "2027-12-14" for v in records))
        cn={r["date"]:r["name"] for r in d["years"]["2027"]["CN"]}
        self.assertEqual(cn["2027-02-05"],"春节")
        self.assertEqual(cn["2027-02-13"],"春节")
        self.assertNotIn("2027-02-14",cn)
        self.assertEqual(cn["2027-12-13"],"南京大屠杀死难者国家公祭日")
        self.assertEqual(anniversary(date(2028,2,29)),date(2029,2,28))

    def test_remote_rejects_foreign_data_and_filters_regions(self):
        items=[dict(date=f"2027-06-0{i}",name=str(i),countryCode="ES",nationalHoliday=True,holidayTypes=["Public"]) for i in range(1,5)]
        items[-1]["nationalHoliday"]=False
        self.assertEqual(len(remote_rows("ES",2027,lambda r,timeout:Response(r,items))),3)
        items[-1]["countryCode"]="CN"
        with self.assertRaises(ValueError):
            remote_rows("ES",2027,lambda r,timeout:Response(r,items))

    def test_no_deletion_on_upstream_failure(self):
        add=(date(2027,6,12),"Fixture day","observance")
        online=build(date(2026,12,14),True,source=lambda cc,yr:{add} if cc=="ES" and yr==2027 else set())
        def fail(*_): raise OSError("offline")
        refreshed=build(date(2027,1,1),True,online,source=fail)
        self.assertIn({"date":"2027-06-12","name":"Fixture day","kind":"observance"},refreshed["years"]["2027"]["ES"])
        self.assertNotIn({"date":"2027-06-12","name":"Fixture day","kind":"observance"},refreshed["years"]["2027"]["CN"])

if __name__ == "__main__":
    unittest.main()
