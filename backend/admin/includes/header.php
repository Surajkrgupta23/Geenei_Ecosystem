<?php
/**
 * Cooperative Clap - Central Web Admin Portal
 * Path: backend/admin/index.php
 * Modern Dashboard with Left Sidebar Navigation & Multi-App Management
 */

session_start();

// Enforce Admin Authentication
if (!isset($_SESSION['admin_user'])) {
    header('Location: login.php');
    exit;
}

$admin = $_SESSION['admin_user'];
$activePage = $activePage ?? 'providers';
$pageTitle = $pageTitle ?? 'Service Provider Approvals';
$pageDesc = $pageDesc ?? 'Review and manage partner verification status across the platform';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Admin Dashboard — Cooperative Clap</title>
    <style>
        :root {
            --primary: #FF5E00;
            --primary-dark: #D44E00;
            --primary-light: #FFF0E6;
            --success: #10B981;
            --warning: #F59E0B;
            --danger: #EF4444;
            --dark: #0F172A;
            --sidebar-bg: #1E293B;
            --sidebar-hover: #334155;
            --sidebar-active: #FF5E00;
            --gray-50: #F8FAFC;
            --gray-100: #F1F5F9;
            --gray-200: #E2E8F0;
            --gray-400: #94A3B8;
            --gray-500: #64748B;
            --white: #FFFFFF;
            --sidebar-width: 260px;
        }
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
        }
        body {
            background-color: var(--gray-50);
            color: var(--dark);
            min-height: 100vh;
            display: flex;
        }

        /* ================= SIDEBAR (LEFT) ================= */
        aside.sidebar {
            width: var(--sidebar-width);
            background: linear-gradient(180deg, #0F172A 0%, #162032 60%, #0B1120 100%);
            color: var(--white);
            height: 100vh;
            position: fixed;
            top: 0;
            left: 0;
            display: flex;
            flex-direction: column;
            justify-content: space-between;
            z-index: 100;
            border-right: 1px solid rgba(255, 255, 255, 0.06);
            box-shadow: 4px 0 24px rgba(15, 23, 42, 0.18);
        }
        .sidebar-brand {
            padding: 22px 18px;
            display: flex;
            align-items: center;
            gap: 12px;
            background: rgba(255, 255, 255, 0.02);
            border-bottom: 1px solid rgba(255, 255, 255, 0.08);
        }
        .brand-logo {
            width: 42px;
            height: 42px;
            background: linear-gradient(135deg, #FF8A00, #FF5E00);
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: center;
            color: white;
            font-size: 20px;
            font-weight: 800;
            border: 1px solid rgba(255, 255, 255, 0.25);
            box-shadow: 0 6px 16px rgba(255, 94, 0, 0.4);
        }
        .brand-text h1 {
            font-size: 16px;
            font-weight: 700;
            color: var(--white);
            line-height: 1.2;
            letter-spacing: -0.2px;
        }
        .brand-text p {
            font-size: 11px;
            color: #94A3B8;
            margin-top: 2px;
        }

        .sidebar-menu {
            flex: 1;
            padding: 18px 14px;
            overflow-y: auto;
        }
        .menu-label {
            font-size: 10.5px;
            text-transform: uppercase;
            letter-spacing: 1px;
            color: #64748B;
            padding: 10px 12px 8px;
            font-weight: 700;
        }
        .nav-item {
            display: flex;
            align-items: center;
            justify-content: space-between;
            width: 100%;
            background: transparent;
            border: 1px solid transparent;
            color: #CBD5E1;
            padding: 12px 14px;
            border-radius: 12px;
            font-size: 13.5px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.22s cubic-bezier(0.4, 0, 0.2, 1);
            margin-bottom: 6px;
            text-align: left;
        }
        .nav-item:hover {
            background-color: rgba(255, 255, 255, 0.07);
            color: var(--white);
            transform: translateX(3px);
        }
        .nav-item.active {
            background: linear-gradient(135deg, #FF7A00 0%, #FF5E00 55%, #E04800 100%);
            color: var(--white);
            border: 1px solid rgba(255, 255, 255, 0.22);
            box-shadow: 0 6px 18px rgba(255, 94, 0, 0.35);
            transform: translateX(0);
        }
        .nav-item .nav-left {
            display: flex;
            align-items: center;
            gap: 10px;
        }
        .nav-badge {
            background: rgba(255, 255, 255, 0.12);
            color: #E2E8F0;
            padding: 2px 8px;
            border-radius: 12px;
            font-size: 11px;
            font-weight: 700;
        }
        .nav-item.active .nav-badge {
            background: rgba(255, 255, 255, 0.22);
            color: #FFFFFF;
        }

        .sidebar-user {
            padding: 16px;
            border-top: 1px solid rgba(255, 255, 255, 0.08);
            background: rgba(15, 23, 42, 0.65);
            backdrop-filter: blur(8px);
            display: flex;
            align-items: center;
            justify-content: space-between;
        }
        .user-info {
            display: flex;
            align-items: center;
            gap: 10px;
        }
        .user-avatar {
            width: 36px;
            height: 36px;
            border-radius: 50%;
            background: var(--primary);
            color: white;
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: 700;
            font-size: 14px;
        }
        .user-name {
            font-size: 13px;
            font-weight: 600;
            color: var(--white);
        }
        .user-role {
            font-size: 11px;
            color: var(--gray-400);
        }
        .btn-logout {
            background: rgba(239, 68, 68, 0.15);
            color: #FCA5A5;
            border: 1px solid rgba(239, 68, 68, 0.3);
            border-radius: 8px;
            padding: 6px 10px;
            font-size: 12px;
            font-weight: 600;
            cursor: pointer;
            text-decoration: none;
            transition: all 0.2s;
        }
        .btn-logout:hover {
            background: var(--danger);
            color: white;
        }

        /* ================= MAIN CONTENT (RIGHT) ================= */
        .main-wrapper {
            margin-left: var(--sidebar-width);
            flex: 1;
            min-width: 0;
            width: calc(100% - var(--sidebar-width));
            min-height: 100vh;
            display: flex;
            flex-direction: column;
        }
        header.top-header {
            background: var(--white);
            border-bottom: 1px solid var(--gray-200);
            padding: 16px 28px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            position: sticky;
            top: 0;
            z-index: 40;
            box-shadow: 0 1px 3px rgba(0,0,0,0.03);
        }
        .page-title h2 {
            font-size: 20px;
            font-weight: 800;
            color: var(--dark);
        }
        .page-title p {
            font-size: 13px;
            color: var(--gray-500);
            margin-top: 2px;
        }
        .header-actions {
            display: flex;
            align-items: center;
            gap: 12px;
        }
        .btn-action-primary {
            background: var(--primary);
            color: white;
            padding: 9px 18px;
            border-radius: 9px;
            font-size: 13px;
            font-weight: 700;
            cursor: pointer;
            border: none;
            display: inline-flex;
            align-items: center;
            gap: 6px;
            transition: all 0.2s;
            box-shadow: 0 2px 8px rgba(255, 94, 0, 0.25);
        }
        .btn-action-primary:hover {
            background: var(--primary-dark);
            transform: translateY(-1px);
        }

        main.content-body {
            padding: 24px 28px;
            max-width: 100%;
            width: 100%;
        }

        /* Stats Cards */
        .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
            gap: 16px;
            margin-bottom: 24px;
        }
        .stat-card {
            background: var(--white);
            padding: 22px;
            border-radius: 14px;
            border: 1px solid var(--gray-200);
            box-shadow: 0 2px 6px rgba(0,0,0,0.02);
            transition: transform 0.2s;
        }
        .stat-card:hover {
            transform: translateY(-2px);
        }
        .stat-title {
            font-size: 12px;
            color: var(--gray-500);
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.5px;
        }
        .stat-value {
            font-size: 32px;
            font-weight: 800;
            margin-top: 8px;
            color: var(--dark);
        }
        .stat-card.all { border-left: 4px solid var(--primary); }
        .stat-card.pending { border-left: 4px solid var(--warning); }
        .stat-card.review { border-left: 4px solid #8B5CF6; }
        .stat-card.verified { border-left: 4px solid var(--success); }
        .stat-card.rejected { border-left: 4px solid var(--danger); }

        .card {
            background: var(--white);
            border-radius: 16px;
            border: 1px solid var(--gray-200);
            padding: 24px;
            box-shadow: 0 4px 12px rgba(0,0,0,0.03);
            transition: transform 0.2s, box-shadow 0.2s, border-color 0.2s;
        }
        a.card:hover {
            transform: translateY(-2px);
            box-shadow: 0 8px 20px rgba(15, 23, 42, 0.08);
            border-color: #CBD5E1;
        }

        /* Tables & Content Cards */
        .content-card {
            background: var(--white);
            border-radius: 16px;
            border: 1px solid var(--gray-200);
            overflow: hidden;
            box-shadow: 0 4px 12px rgba(0,0,0,0.03);
        }
        .card-header {
            padding: 20px 24px;
            border-bottom: 1px solid var(--gray-200);
            display: flex;
            justify-content: space-between;
            align-items: center;
            flex-wrap: wrap;
            gap: 16px;
        }
        .card-title h3 {
            font-size: 17px;
            font-weight: 700;
            color: var(--dark);
        }
        .card-title p {
            font-size: 13px;
            color: var(--gray-500);
            margin-top: 2px;
        }
        .filters {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
        }
        .filter-btn {
            background: var(--gray-100);
            border: 1px solid var(--gray-200);
            color: var(--gray-500);
            padding: 8px 16px;
            border-radius: 8px;
            font-size: 13px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.2s;
        }
        .filter-btn:hover {
            background: var(--gray-200);
            color: var(--dark);
        }
        .filter-btn.active {
            background: var(--primary);
            color: var(--white);
            border-color: var(--primary);
        }

        .table-responsive {
            overflow-x: auto;
        }
        table {
            width: 100%;
            border-collapse: collapse;
            text-align: left;
        }
        th {
            background: #F8FAFC;
            padding: 12px 14px;
            font-size: 11.5px;
            font-weight: 700;
            color: var(--gray-500);
            text-transform: uppercase;
            letter-spacing: 0.45px;
            border-bottom: 1px solid var(--gray-200);
            white-space: nowrap;
        }
        td {
            padding: 14px;
            border-bottom: 1px solid var(--gray-200);
            font-size: 13.5px;
            vertical-align: middle;
        }
        tr:hover td {
            background-color: #FAFCFE;
        }
        .provider-info {
            display: flex;
            align-items: flex-start;
            gap: 12px;
            min-width: 230px;
        }
        .avatar, .avatar-img {
            width: 44px;
            height: 44px;
            border-radius: 50%;
            flex-shrink: 0;
            border: 2px solid #FFE4D1;
            box-shadow: 0 2px 6px rgba(15, 23, 42, 0.08);
        }
        .avatar {
            background: var(--primary-light);
            color: var(--primary);
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: 800;
            font-size: 16px;
        }
        .avatar-img {
            object-fit: cover;
            background: #FFF7ED;
            display: block;
            cursor: pointer;
        }
        .provider-name {
            font-weight: 700;
            font-size: 14px;
            color: var(--dark);
            line-height: 1.25;
        }
        .provider-id {
            font-size: 11.5px;
            color: var(--gray-500);
            margin-top: 2px;
        }
        .provider-docs-wrap {
            display: flex;
            flex-wrap: wrap;
            gap: 5px;
            margin-top: 7px;
        }
        .doc-pill {
            display: inline-flex;
            align-items: center;
            gap: 5px;
            background: #F0F9FF;
            border: 1px solid #BAE6FD;
            color: #0369A1;
            padding: 3px 8px;
            border-radius: 6px;
            font-size: 11px;
            font-weight: 600;
            white-space: nowrap;
        }
        .doc-pill a {
            color: #0284C7;
            font-weight: 700;
            text-decoration: none;
            background: #FFFFFF;
            border: 1px solid #BAE6FD;
            padding: 1px 5px;
            border-radius: 4px;
        }
        .doc-pill a:hover {
            background: #0284C7;
            color: #FFFFFF;
        }
        .badge {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            padding: 5px 11px;
            border-radius: 999px;
            font-size: 11.5px;
            font-weight: 700;
            text-transform: capitalize;
            white-space: nowrap;
            line-height: 1.25;
        }
        .badge.pending_verification {
            background: #FEF3C7;
            color: #92400E;
            border: 1px solid #FDE68A;
        }
        .badge.interview_scheduled {
            background: #DBEAFE;
            color: #1E40AF;
            border: 1px solid #BFDBFE;
        }
        .badge.under_review {
            background: #EDE9FE;
            color: #5B21B6;
            border: 1px solid #DDD6FE;
        }
        .badge.verified, .badge.badge-verified {
            background: #D1FAE5;
            color: #065F46;
            border: 1px solid #A7F3D0;
        }
        .badge.rejected, .badge.badge-rejected {
            background: #FEE2E2;
            color: #991B1B;
            border: 1px solid #FECACA;
        }
        .badge.active {
            background: #D1FAE5;
            color: #065F46;
        }
        .skills-chips {
            display: flex;
            flex-wrap: wrap;
            gap: 5px;
            max-width: 240px;
            min-width: 145px;
        }
        .chip {
            background: #F1F5F9;
            border: 1px solid #E2E8F0;
            color: #334155;
            padding: 4px 9px;
            border-radius: 7px;
            font-size: 11.5px;
            font-weight: 600;
            white-space: nowrap;
        }
        .toolbar-controls {
            display: flex;
            align-items: center;
            gap: 12px;
            flex-wrap: wrap;
        }
        .search-box {
            padding: 8px 13px;
            border: 1.5px solid var(--gray-200);
            border-radius: 9px;
            font-size: 13px;
            min-width: 220px;
            outline: none;
            transition: all 0.2s;
            background: #F8FAFC;
        }
        .search-box:focus {
            background: #FFFFFF;
            border-color: var(--primary);
            box-shadow: 0 0 0 3px rgba(255, 94, 0, 0.1);
        }
        .action-btns {
            display: flex;
            flex-wrap: wrap;
            gap: 6px;
        }
        .actions-stack {
            display: flex;
            flex-direction: column;
            gap: 6px;
            min-width: 165px;
        }
        .actions-row {
            display: flex;
            gap: 6px;
            flex-wrap: wrap;
        }
        .btn-view {
            background: #F8FAFC;
            color: #1E293B;
            border: 1px solid #CBD5E1 !important;
        }
        .btn-view:hover {
            background: #E2E8F0;
        }
        .btn-push {
            background: #EEF2FF;
            color: #4338CA;
            border: 1px solid #C7D2FE !important;
        }
        .btn-push:hover {
            background: #4F46E5;
            color: white;
        }
        .btn {
            border: none;
            padding: 6px 10px;
            border-radius: 6px;
            font-size: 11.5px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.2s;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 4px;
            white-space: nowrap;
        }
        .btn-approve {
            background: #10B981;
            color: white;
        }
        .btn-approve:hover {
            background: #059669;
        }
        .btn-reject {
            background: #EF4444;
            color: white;
        }
        .btn-reject:hover {
            background: #DC2626;
        }
        .btn-schedule {
            background: #2563EB;
            color: white;
        }
        .btn-schedule:hover {
            background: #1D4ED8;
        }
        .btn-pass-l1 {
            background: #7C3AED;
            color: white;
        }
        .btn-pass-l1:hover {
            background: #6D28D9;
        }
        .btn-delete {
            background: #FEE2E2;
            color: #991B1B;
            border: 1px solid #FECACA;
        }
        .btn-delete:hover {
            background: #EF4444;
            color: white;
        }
        .empty-state {
            text-align: center;
            padding: 60px 20px;
            color: var(--gray-500);
        }
        .toast {
            position: fixed;
            bottom: 24px;
            right: 24px;
            background: var(--dark);
            color: white;
            padding: 14px 20px;
            border-radius: 10px;
            font-size: 14px;
            font-weight: 600;
            box-shadow: 0 6px 20px rgba(0,0,0,0.18);
            display: none;
            z-index: 1000;
            animation: slideIn 0.3s forwards;
        }
        .toast.error {
            background: #DC2626;
        }
        @keyframes slideIn {
            from { transform: translateY(20px); opacity: 0; }
            to { transform: translateY(0); opacity: 1; }
        }

        /* Modal Styles */
        .modal-overlay {
            position: fixed;
            top: 0;
            left: 0;
            right: 0;
            bottom: 0;
            background: rgba(15, 23, 42, 0.65);
            display: none;
            align-items: center;
            justify-content: center;
            padding: 16px;
            z-index: 200;
            backdrop-filter: blur(2px);
        }
        .modal-overlay.active {
            display: flex;
        }
        .modal {
            background: var(--white);
            border-radius: 18px;
            width: 100%;
            max-width: 500px;
            max-height: 92vh;
            overflow-y: auto;
            padding: 26px;
            box-shadow: 0 20px 40px rgba(0,0,0,0.22);
            animation: modalFadeIn 0.25s ease;
        }
        @keyframes modalFadeIn {
            from { opacity: 0; transform: scale(0.95); }
            to { opacity: 1; transform: scale(1); }
        }
        .modal-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 20px;
        }
        .modal-header h3 {
            font-size: 18px;
            font-weight: 700;
            color: var(--dark);
        }
        .modal-close {
            background: none;
            border: none;
            font-size: 22px;
            cursor: pointer;
            color: var(--gray-500);
        }
        .modal-group {
            margin-bottom: 16px;
        }
        .modal-group label {
            display: block;
            font-size: 13px;
            font-weight: 600;
            color: var(--dark);
            margin-bottom: 6px;
        }
        .modal-input, .modal-textarea {
            width: 100%;
            padding: 11px 14px;
            border: 1.5px solid var(--gray-200);
            border-radius: 9px;
            font-size: 14px;
            outline: none;
            transition: all 0.2s;
        }
        .modal-input:focus, .modal-textarea:focus {
            border-color: var(--primary);
            box-shadow: 0 0 0 3px rgba(255, 94, 0, 0.12);
        }
        .modal-footer {
            display: flex;
            justify-content: flex-end;
            gap: 10px;
            margin-top: 24px;
        }
        .btn-cancel {
            background: var(--gray-100);
            border: 1px solid var(--gray-200);
            color: var(--dark);
            padding: 9px 18px;
            border-radius: 8px;
            font-size: 13px;
            font-weight: 600;
            cursor: pointer;
        }
        /* Mobile Menu Button & Overlay */
        .mobile-menu-btn {
            display: none;
            background: var(--gray-100);
            border: 1px solid var(--gray-200);
            color: var(--dark);
            width: 40px;
            height: 40px;
            border-radius: 10px;
            font-size: 20px;
            align-items: center;
            justify-content: center;
            cursor: pointer;
            flex-shrink: 0;
        }
        .sidebar-overlay {
            display: none;
            position: fixed;
            inset: 0;
            background: rgba(15, 23, 42, 0.55);
            backdrop-filter: blur(2px);
            z-index: 95;
        }
        .sidebar-overlay.active {
            display: block;
        }

        @media (max-width: 900px) {
            aside.sidebar {
                transform: translateX(-100%);
                transition: transform 0.28s cubic-bezier(0.4, 0, 0.2, 1);
            }
            aside.sidebar.open {
                transform: translateX(0);
            }
            .main-wrapper {
                margin-left: 0 !important;
                width: 100% !important;
            }
            .mobile-menu-btn {
                display: inline-flex;
            }
            .top-header {
                padding: 14px 16px !important;
                display: flex;
                align-items: center;
                gap: 12px;
            }
            .page-title h2 {
                font-size: 18px !important;
            }
            .page-title p {
                font-size: 12px !important;
            }
            .content-body {
                padding: 14px !important;
            }
            .stats-grid {
                grid-template-columns: repeat(auto-fit, minmax(145px, 1fr)) !important;
                gap: 10px !important;
            }
            .card-header {
                flex-direction: column;
                align-items: flex-start !important;
                gap: 12px;
            }
            .filter-tabs {
                display: flex;
                flex-wrap: wrap;
                gap: 6px;
                width: 100%;
            }
            .table-responsive, .table-wrapper, .card {
                overflow-x: auto;
                -webkit-overflow-scrolling: touch;
            }
            .modal-content {
                width: 94% !important;
                max-width: 94% !important;
                padding: 18px !important;
                max-height: 90vh;
                overflow-y: auto;
            }
        }
    </style>
</head>
<body>

    <!-- Mobile Sidebar Overlay -->
    <div class="sidebar-overlay" id="sidebar-overlay" onclick="toggleMobileSidebar(false)"></div>

    <!-- ================= LEFT SIDEBAR ================= -->
    <aside class="sidebar" id="admin-sidebar">
        <div>
            <!-- Brand -->
            <div class="sidebar-brand">
                <div class="brand-logo">CP</div>
                <div class="brand-text">
                    <h1>Cooperative Clap</h1>
                    <p>Central Admin Portal</p>
                </div>
            </div>

            <!-- Navigation Links -->
            <div class="sidebar-menu">
                <div class="menu-label">CORE OPERATIONS</div>
                <a href="index.php" class="nav-item <?= $activePage === 'dashboard' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>📊</span>
                        <span>Dashboard</span>
                    </div>
                </a>

                <a href="providers.php" class="nav-item <?= $activePage === 'providers' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>👥</span>
                        <span>Service Providers</span>
                    </div>
                    <span class="nav-badge" id="side-count-providers">-</span>
                </a>

                <a href="bookings.php" class="nav-item <?= $activePage === 'bookings' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>📅</span>
                        <span>Bookings</span>
                    </div>
                </a>

                <a href="availability.php" class="nav-item <?= $activePage === 'availability' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>🧭</span>
                        <span>Availability Checker</span>
                    </div>
                </a>

                <a href="categories.php" class="nav-item <?= $activePage === 'categories' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>🏷️</span>
                        <span>Service Categories</span>
                    </div>
                    <span class="nav-badge" id="side-count-categories">-</span>
                </a>

                <a href="services.php" class="nav-item <?= $activePage === 'services' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>🛠️</span>
                        <span>Services & Pricing</span>
                    </div>
                    <span class="nav-badge" id="side-count-services">-</span>
                </a>

                <a href="settings.php" class="nav-item <?= $activePage === 'settings' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>⚙️</span>
                        <span>Service Provider App Settings</span>
                    </div>
                </a>

                <a href="templates.php" class="nav-item <?= $activePage === 'templates' ? 'active' : '' ?>" style="text-decoration: none;">
                    <div class="nav-left">
                        <span>🔔</span>
                        <span>Notification Templates</span>
                    </div>
                    <span class="nav-badge" id="side-count-templates">-</span>
                </a>

                <!-- <div class="menu-label" style="margin-top: 20px;">APPS ECOSYSTEM</div>
                
                <div class="nav-item" style="opacity: 0.8; cursor: default;">
                    <div class="nav-left">
                        <span>ðŸ“±</span>
                        <span>App 1: Provider App</span>
                    </div>
                    <span class="badge active" style="font-size: 10px; padding: 2px 6px;">Live</span>
                </div>

                <div class="nav-item" style="opacity: 0.5; cursor: not-allowed;">
                    <div class="nav-left">
                        <span>ðŸ›ï¸</span>
                        <span>App 2: Customer App</span>
                    </div>
                    <span style="font-size: 10px; color: var(--gray-400);">Soon</span>
                </div>

                <div class="nav-item" style="opacity: 0.5; cursor: not-allowed;">
                    <div class="nav-left">
                        <span>ðŸšš</span>
                        <span>App 3: Delivery App</span>
                    </div>
                    <span style="font-size: 10px; color: var(--gray-400);">Soon</span>
                </div> -->
            </div>
        </div>

        <!-- Sidebar User Card at Bottom -->
        <div class="sidebar-user">
            <div class="user-info">
                <div class="user-avatar"><?= strtoupper(substr($admin['name'] ?? 'A', 0, 1)) ?></div>
                <div>
                    <div class="user-name"><?= htmlspecialchars($admin['name'] ?? 'Super Admin') ?></div>
                    <div class="user-role">@<?= htmlspecialchars($admin['username'] ?? 'admin') ?></div>
                </div>
            </div>
            <a href="logout.php" class="btn-logout" title="Log Out">Logout 🚪</a>
        </div>
    </aside>

    <!-- Toast Notification -->
    <div id="toast" class="toast"></div>

    <!-- Shared Admin Helpers (Loaded before page scripts) -->
    <script>
        const API_URL = '../provider_backend/api/index.php';

        function escapeHtml(str) {
            if (str === null || str === undefined) return '';
            return String(str).replace(/[&<>'"]/g, tag => ({
                '&': '&amp;',
                '<': '&lt;',
                '>': '&gt;',
                "'": '&#039;',
                '"': '&quot;'
            }[tag] || tag));
        }

        let _toastTimer = null;
        function showToast(msg, isError = false) {
            const toast = document.getElementById('toast');
            if (!toast) return;
            toast.innerText = msg;
            toast.classList.toggle('error', !!isError);
            toast.style.display = 'block';
            if (_toastTimer) clearTimeout(_toastTimer);
            _toastTimer = setTimeout(() => {
                toast.style.display = 'none';
            }, 3500);
        }

        function resolveBackendAssetUrl(rawPath) {
            if (!rawPath) return '';
            let path = String(rawPath).trim().replace(/\\/g, '/');
            if (!path) return '';
            if (/^data:|^blob:/i.test(path)) return path;
            if (/^https?:\/\//i.test(path)) {
                try {
                    const u = new URL(path);
                    const currentBareHost = window.location.hostname.replace(/^www\./i, '');
                    const urlBareHost = u.hostname.replace(/^www\./i, '');
                    if (urlBareHost === currentBareHost) {
                        const m = u.pathname.match(/\/?(uploads\/.+|assets\/.+)$/i);
                        if (m) return '../' + m[1];
                    }
                } catch (_) {}
                return path;
            }
            path = path.replace(/^\/+/, '');
            const relMatch = path.match(/(uploads\/.+|assets\/.+)$/i);
            if (relMatch) return '../' + relMatch[1];
            return '../' + path;
        }

        function extractUploadPath(rawPath) {
            if (!rawPath) return '';
            const clean = String(rawPath).trim().replace(/\\/g, '/');
            const m = clean.match(/(uploads\/.+)$/i);
            return m ? m[1] : clean.replace(/^\/+/, '');
        }

        function handleImageLoadError(imgEl, rawPath, fallbackInitial) {
            if (!imgEl) return;
            if (!imgEl.dataset.retried) {
                imgEl.dataset.retried = '1';
                const rel = extractUploadPath(rawPath);
                if (rel) {
                    imgEl.src = `${API_URL}?action=view-photo&file=${encodeURIComponent(rel)}`;
                    return;
                }
            }
            const fallback = document.createElement('div');
            fallback.className = 'avatar';
            fallback.textContent = fallbackInitial || 'P';
            if (imgEl.parentNode) {
                imgEl.parentNode.replaceChild(fallback, imgEl);
            }
        }

        function toggleMobileSidebar(force) {
            const sidebar = document.getElementById('admin-sidebar');
            const overlay = document.getElementById('sidebar-overlay');
            if (!sidebar || !overlay) return;
            const shouldOpen = typeof force === 'boolean' ? force : !sidebar.classList.contains('open');
            sidebar.classList.toggle('open', shouldOpen);
            overlay.classList.toggle('active', shouldOpen);
        }
    </script>

    <!-- ================= RIGHT CONTENT AREA ================= -->
    <div class="main-wrapper">
        <header class="top-header">
            <button type="button" class="mobile-menu-btn" onclick="toggleMobileSidebar()" aria-label="Menu">☰</button>
            <div class="page-title">
                <h2 id="header-title"><?= htmlspecialchars($pageTitle) ?></h2>
                <p id="header-desc"><?= htmlspecialchars($pageDesc) ?></p>
            </div>
        </header>

        <main class="content-body">
