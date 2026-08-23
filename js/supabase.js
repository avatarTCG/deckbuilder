const SUPABASE_URL = "https://mszzrhyigzheaznudsld.supabase.co";
const SUPABASE_PUBLISHABLE_KEY = "sb_publishable_bGSBlpU-1t9akkdCwORu_g_k_Xbu6Mh";

export const supabase = window.supabase.createClient(
    SUPABASE_URL,
    SUPABASE_PUBLISHABLE_KEY
);