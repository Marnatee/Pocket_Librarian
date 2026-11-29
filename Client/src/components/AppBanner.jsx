// Presentation layer / UI
// Persistent application banner shared by the Home, Member, and Staff pages.

import { useState } from "react";
import ConnectionStatusDashboard from "./ConnectionStatusDashboard";

function AppBanner({
    currentPage,
    onPageChange,
    currentUser,
    authMessage,
    onSignIn,
    onOpenSignUp,
    onSignOut,
    onOpenPipeline,
    statuses,
    isRefreshing,
    lastChecked,
    onRefresh,
    onManualDatabaseConnect,
}) {
    const [email, setEmail] = useState("");
    const [password, setPassword] = useState("");

    function handleSignIn(event) {
        event.preventDefault();
        onSignIn({ email, password });
    }

    return (
        <header className="app-banner">
            <div className="app-banner-brand">
                <p className="brand-kicker">Pocket Librarian</p>
                <p className="brand-subtitle">A calmer way to manage your library</p>
                <svg
                    className="brand-book-mark"
                    viewBox="0 0 140 96"
                    role="img"
                    aria-label="Open book"
                >
                    <path
                        d="M10 14c22-8 42-6 60 7v58c-18-13-38-15-60-7V14Z"
                        fill="#f6d48d"
                    />
                    <path
                        d="M130 14c-22-8-42-6-60 7v58c18-13 38-15 60-7V14Z"
                        fill="#f6d48d"
                    />
                    <path
                        d="M70 21v58"
                        fill="none"
                        stroke="#17384d"
                        strokeLinecap="round"
                        strokeWidth="4"
                    />
                    <path
                        d="M18 23v40c17-4 33-3 46 5M122 23v40c-17-4-33-3-46 5"
                        fill="none"
                        stroke="#8b5e34"
                        strokeLinecap="round"
                        strokeWidth="3"
                    />
                    <path
                        d="M10 14c22-8 42-6 60 7M130 14c-22-8-42-6-60 7"
                        fill="none"
                        stroke="#b7d9e8"
                        strokeLinecap="round"
                        strokeWidth="4"
                    />
                </svg>
            </div>

            <nav className="page-navigation" aria-label="Main navigation">
                <button
                    className={currentPage === "home" ? "active" : ""}
                    type="button"
                    onClick={() => onPageChange("home")}
                >
                    Home page
                </button>
                {currentUser && (
                    <button
                        className={currentPage === "member" ? "active" : ""}
                        type="button"
                        onClick={() => onPageChange("member")}
                    >
                        Member page
                    </button>
                )}
                {currentUser?.role === "Staff" && (
                    <button
                        className={currentPage === "staff" ? "active" : ""}
                        type="button"
                        onClick={() => onPageChange("staff")}
                    >
                        Staff page
                    </button>
                )}
            </nav>

            <form className="login-panel" onSubmit={handleSignIn}>
                <p className="login-panel-title">
                    {currentUser ? `${currentUser.email} (${currentUser.role})` : "Staff / member login"}
                </p>
                {!currentUser && <div className="login-fields">
                    <label htmlFor="account-email">
                        Email
                        <input
                            id="account-email"
                            type="email"
                            value={email}
                            onChange={(event) => setEmail(event.target.value)}
                        />
                    </label>
                    <label htmlFor="account-password">
                        Password
                        <input
                            id="account-password"
                            type="password"
                            value={password}
                            onChange={(event) => setPassword(event.target.value)}
                        />
                    </label>
                </div>}
                <div className={`login-actions${currentUser ? " signed-in-actions" : ""}`}>
                    {currentUser ? (
                        <button className="login-button" type="button" onClick={onSignOut}>
                            Sign out
                        </button>
                    ) : (
                        <>
                            <button className="login-button" type="submit">
                                Sign in
                            </button>
                            <button className="login-button" type="button" onClick={onOpenSignUp}>
                                Sign up
                            </button>
                        </>
                    )}
                </div>
                {authMessage && <p className="login-message" role="status">{authMessage}</p>}
            </form>

            <ConnectionStatusDashboard
                statuses={statuses}
                isRefreshing={isRefreshing}
                lastChecked={lastChecked}
                onRefresh={onRefresh}
                onOpenPipeline={onOpenPipeline}
                onManualDatabaseConnect={onManualDatabaseConnect}
            />
        </header>
    );
}

export default AppBanner;
