export interface User {
  id: number;
  name: string;
  username: string;
  email: string;
  role: 'Admin' | 'Doctor' | 'Nurse' | 'Patient' | 'Laboratory' | 'Accountant';
  locale?: 'en' | 'fr' | 'ar' | null;
  profile_photo_path?: string | null;
  profile_photo_url?: string | null;
}
