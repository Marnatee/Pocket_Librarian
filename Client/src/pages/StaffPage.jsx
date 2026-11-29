// Presentation layer / UI
// Staff page feature navigation and staff-only tools.

import { useCallback, useEffect, useState } from "react";
import ReturnsQueueManager from "../components/ReturnsQueueManager";
import FulfillmentQueueManager from "../components/FulfillmentQueueManager";
import CatalogueAdministrationManager from "../components/CatalogueAdministrationManager";

const taskCountEndpoints = {
    returns: "/api/returnsqueue/all-pending",
    fulfillment: "/api/fulfillmentqueue/all-pending",
    catalogue: "/api/catalogue-admin/donations?status=Pending",
};

const initialTaskCounts = {
    returns: null,
    fulfillment: null,
    catalogue: null,
};

function getTaskCountText(count, isLoading) {
    if (isLoading) return "Checking waiting tasks...";
    if (count === null) return "Task count unavailable";
    return `${count} tasks waiting to do`;
}

function StaffPage({ currentUser }) {
    const [activeFeature, setActiveFeature] = useState(null);
    const [taskCounts, setTaskCounts] = useState(initialTaskCounts);
    const [isLoadingCounts, setIsLoadingCounts] = useState(true);

    const loadTaskCounts = useCallback(async () => {
        setIsLoadingCounts(true);

        const results = await Promise.all(
            Object.entries(taskCountEndpoints).map(async ([feature, endpoint]) => {
                try {
                    const response = await fetch(endpoint, { credentials: "include" });
                    const data = await response.json().catch(() => null);

                    if (!response.ok || !Array.isArray(data)) {
                        throw new Error("Task count request failed.");
                    }

                    return [feature, data.length];
                } catch {
                    return [feature, null];
                }
            })
        );

        setTaskCounts(Object.fromEntries(results));
        setIsLoadingCounts(false);
    }, []);

    useEffect(() => {
        const initialLoad = window.setTimeout(() => {
            loadTaskCounts();
        }, 0);

        return () => window.clearTimeout(initialLoad);
    }, [loadTaskCounts]);

    function closeFeature() {
        setActiveFeature(null);
        loadTaskCounts();
    }

    return (
        <section className="page-view" aria-labelledby="staff-page-heading">
            <div className="page-introduction">
                <p className="page-eyebrow">Staff workspace</p>
                <h1 id="staff-page-heading">Staff Page</h1>
                <p>Staff tools to manage library operations.</p>
            </div>

            {activeFeature === "Returns queue" ? (
                <div className="feature-view">
                    <button
                        className="btn-back-to-features"
                        type="button"
                        onClick={closeFeature}
                    >
                        ← Back to Features
                    </button>
                    <ReturnsQueueManager currentUser={currentUser} />
                </div>
            ) : activeFeature === "Fulfillment queue" ? (
                <div className="feature-view">
                    <button
                        className="btn-back-to-features"
                        type="button"
                        onClick={closeFeature}
                    >
                        ← Back to Features
                    </button>
                    <FulfillmentQueueManager currentUser={currentUser} />
                </div>
            ) : activeFeature === "Catalogue administration" ? (
                <div className="feature-view">
                    <button
                        className="btn-back-to-features"
                        type="button"
                        onClick={closeFeature}
                    >
                        ← Back to Features
                    </button>
                    <CatalogueAdministrationManager />
                </div>
            ) : (
                <div className="feature-grid">
                    <button
                        className="feature-placeholder-clickable staff-feature-card"
                        type="button"
                        onClick={() => setActiveFeature("Returns queue")}
                    >
                        <div className="feature-card-content">
                            <h3>Returns queue</h3>
                            <p>Process returned books and assign new tasks</p>
                        </div>
                        <span className="feature-task-count">
                            {getTaskCountText(taskCounts.returns, isLoadingCounts)}
                        </span>
                    </button>
                    <button
                        className="feature-placeholder-clickable staff-feature-card"
                        type="button"
                        onClick={() => setActiveFeature("Fulfillment queue")}
                    >
                        <div className="feature-card-content">
                            <h3>Fulfillment queue</h3>
                            <p>Locate reserved books and prepare for member pickup</p>
                        </div>
                        <span className="feature-task-count">
                            {getTaskCountText(taskCounts.fulfillment, isLoadingCounts)}
                        </span>
                    </button>
                    <button
                        className="feature-placeholder-clickable staff-feature-card"
                        type="button"
                        onClick={() => setActiveFeature("Catalogue administration")}
                    >
                        <div className="feature-card-content">
                            <h3>Catalogue administration</h3>
                            <p>Manage catalogue records, donations, and physical copies</p>
                        </div>
                        <span className="feature-task-count">
                            {getTaskCountText(taskCounts.catalogue, isLoadingCounts)}
                        </span>
                    </button>
                </div>
            )}
        </section>
    );
}

export default StaffPage;
