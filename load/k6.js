// Realistic traffic: what the page does in the browser of a visitor. GET only, so no fake report.
// Usage: make load
import http from "k6/http";
import { sleep } from "k6";

const APP = "http://houmaops:30080"; // the Ingress, seen from the Docker network of minikube

export const options = {
  vus: 20,
  duration: __ENV.DURATION || "1m",
  // Our SLO, and nothing else: at most 1% of API requests fail. It has no target for speed.
  thresholds: { "http_req_failed{slo:api}": ["rate<=0.01"] },
};

// Same definition of a failure as the SLO: a 5xx, or no answer.
http.setResponseCallback(http.expectedStatuses({ min: 200, max: 499 }));

const get = (path, slo) => ["GET", APP + path, null, { tags: { slo } }];

export default function () {
  if (__ITER === 0) {
    sleep(Math.random() * 5); // visitors do not all arrive at the same moment
    http.batch([get("/", "page"), get("/index.js", "page"), get("/index.css", "page")]);
  }
  // The refresh of the page, every 5 seconds.
  http.batch([get("/api/status", "api"), get("/api/incidents", "api"), get("/self", "page")]);
  sleep(5);
}
