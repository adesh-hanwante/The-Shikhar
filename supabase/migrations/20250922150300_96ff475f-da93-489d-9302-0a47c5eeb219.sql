-- Create user profiles table
CREATE TABLE public.profiles (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  full_name TEXT NOT NULL,
  user_type TEXT NOT NULL CHECK (user_type IN ('client', 'advisor')),
  phone TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create advisors table
CREATE TABLE public.advisors (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  sebi_registration TEXT NOT NULL UNIQUE,
  specializations TEXT[] NOT NULL DEFAULT '{}',
  experience_years INTEGER NOT NULL DEFAULT 0,
  bio TEXT,
  student_fee DECIMAL(10,2) NOT NULL DEFAULT 500.00,
  business_fee DECIMAL(10,2) NOT NULL DEFAULT 1500.00,
  rating DECIMAL(3,2) DEFAULT 0.00,
  total_reviews INTEGER DEFAULT 0,
  is_verified BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create appointments table
CREATE TABLE public.appointments (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  client_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  advisor_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  appointment_date TIMESTAMP WITH TIME ZONE NOT NULL,
  duration_minutes INTEGER NOT NULL DEFAULT 30,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'completed', 'cancelled')),
  client_type TEXT NOT NULL CHECK (client_type IN ('student', 'business_owner')),
  session_fee DECIMAL(10,2) NOT NULL,
  is_paid BOOLEAN DEFAULT false,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create payments table
CREATE TABLE public.payments (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  appointment_id UUID NOT NULL REFERENCES public.appointments(id) ON DELETE CASCADE,
  client_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  advisor_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount DECIMAL(10,2) NOT NULL,
  currency TEXT NOT NULL DEFAULT 'INR',
  payment_status TEXT NOT NULL DEFAULT 'pending' CHECK (payment_status IN ('pending', 'completed', 'failed', 'refunded')),
  payment_method TEXT,
  transaction_id TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create chat messages table
CREATE TABLE public.chat_messages (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  appointment_id UUID NOT NULL REFERENCES public.appointments(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  message TEXT NOT NULL,
  is_read BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create financial data table for client dashboard
CREATE TABLE public.financial_data (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  month_year DATE NOT NULL,
  income DECIMAL(12,2) DEFAULT 0.00,
  expenses DECIMAL(12,2) DEFAULT 0.00,
  savings DECIMAL(12,2) DEFAULT 0.00,
  expense_categories JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(user_id, month_year)
);

-- Create articles table for financial literacy
CREATE TABLE public.articles (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  content TEXT NOT NULL,
  excerpt TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('budgeting', 'saving', 'investing', 'insurance', 'taxes', 'retirement')),
  author TEXT NOT NULL,
  is_published BOOLEAN DEFAULT true,
  read_time_minutes INTEGER DEFAULT 5,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable Row Level Security
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.advisors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.financial_data ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.articles ENABLE ROW LEVEL SECURITY;

-- Create RLS policies for profiles
CREATE POLICY "Users can view their own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can update their own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own profile" ON public.profiles
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Create RLS policies for advisors
CREATE POLICY "Anyone can view verified advisors" ON public.advisors
  FOR SELECT USING (is_verified = true);

CREATE POLICY "Advisors can update their own profile" ON public.advisors
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Advisors can insert their own profile" ON public.advisors
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Create RLS policies for appointments
CREATE POLICY "Users can view their own appointments" ON public.appointments
  FOR SELECT USING (auth.uid() = client_id OR auth.uid() = advisor_id);

CREATE POLICY "Clients can create appointments" ON public.appointments
  FOR INSERT WITH CHECK (auth.uid() = client_id);

CREATE POLICY "Participants can update appointments" ON public.appointments
  FOR UPDATE USING (auth.uid() = client_id OR auth.uid() = advisor_id);

-- Create RLS policies for payments
CREATE POLICY "Users can view their own payments" ON public.payments
  FOR SELECT USING (auth.uid() = client_id OR auth.uid() = advisor_id);

CREATE POLICY "System can insert payments" ON public.payments
  FOR INSERT WITH CHECK (true);

-- Create RLS policies for chat messages
CREATE POLICY "Appointment participants can view messages" ON public.chat_messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.appointments 
      WHERE id = appointment_id AND (client_id = auth.uid() OR advisor_id = auth.uid())
    )
  );

CREATE POLICY "Appointment participants can send messages" ON public.chat_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id AND
    EXISTS (
      SELECT 1 FROM public.appointments 
      WHERE id = appointment_id AND (client_id = auth.uid() OR advisor_id = auth.uid())
    )
  );

-- Create RLS policies for financial data
CREATE POLICY "Users can view their own financial data" ON public.financial_data
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can manage their own financial data" ON public.financial_data
  FOR ALL USING (auth.uid() = user_id);

-- Create RLS policies for articles
CREATE POLICY "Anyone can view published articles" ON public.articles
  FOR SELECT USING (is_published = true);

-- Create indexes for better performance
CREATE INDEX idx_profiles_user_id ON public.profiles(user_id);
CREATE INDEX idx_advisors_user_id ON public.advisors(user_id);
CREATE INDEX idx_advisors_specializations ON public.advisors USING gin(specializations);
CREATE INDEX idx_appointments_client_id ON public.appointments(client_id);
CREATE INDEX idx_appointments_advisor_id ON public.appointments(advisor_id);
CREATE INDEX idx_appointments_date ON public.appointments(appointment_date);
CREATE INDEX idx_chat_messages_appointment_id ON public.chat_messages(appointment_id);
CREATE INDEX idx_financial_data_user_month ON public.financial_data(user_id, month_year);
CREATE INDEX idx_articles_category ON public.articles(category);
CREATE INDEX idx_articles_slug ON public.articles(slug);

-- Create function to update timestamps
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = public;

-- Create triggers for automatic timestamp updates
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_advisors_updated_at
  BEFORE UPDATE ON public.advisors
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_appointments_updated_at
  BEFORE UPDATE ON public.appointments
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_payments_updated_at
  BEFORE UPDATE ON public.payments
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_financial_data_updated_at
  BEFORE UPDATE ON public.financial_data
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_articles_updated_at
  BEFORE UPDATE ON public.articles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Create function to handle new user profile creation
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (user_id, email, full_name, user_type)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', 'User'),
    COALESCE(NEW.raw_user_meta_data ->> 'user_type', 'client')
  );
  RETURN NEW;
END;
$$;

-- Create trigger for new user profile creation
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- Insert sample financial literacy articles
INSERT INTO public.articles (title, slug, content, excerpt, category, author, read_time_minutes) VALUES
('The Basics of Budgeting', 'basics-of-budgeting', 'Creating a budget is the foundation of financial health. A budget helps you track your income and expenses, ensuring you live within your means and save for the future. Start by listing all your income sources, then categorize your expenses into needs (rent, groceries, utilities) and wants (entertainment, dining out). The 50/30/20 rule is a good starting point: 50% for needs, 30% for wants, and 20% for savings and debt repayment.', 'Learn how to create and maintain a budget that works for your lifestyle and financial goals.', 'budgeting', 'Financial Team', 8),
('Emergency Fund Essentials', 'emergency-fund-essentials', 'An emergency fund is a cash reserve specifically set aside for unexpected expenses like medical bills, car repairs, or job loss. Financial experts recommend saving 3-6 months worth of living expenses. Start small - even ₹500 per month can build a substantial fund over time. Keep your emergency fund in a separate, easily accessible savings account.', 'Why every person needs an emergency fund and how to build one step by step.', 'saving', 'Financial Team', 6),
('Investment Basics for Beginners', 'investment-basics-beginners', 'Investing allows your money to grow over time through compound interest. Start with understanding different investment types: mutual funds, stocks, bonds, and fixed deposits. Diversification is key - dont put all your money in one investment. Consider your risk tolerance and investment timeline. For beginners, systematic investment plans (SIPs) in mutual funds are a great starting point.', 'A comprehensive guide to getting started with investments in India.', 'investing', 'Financial Team', 10),
('Understanding Insurance Needs', 'understanding-insurance-needs', 'Insurance protects you and your family from financial hardship due to unexpected events. Health insurance is mandatory - medical costs can quickly drain your savings. Term life insurance provides financial security for your dependents. Consider auto insurance if you own a vehicle. Avoid over-insuring or buying unnecessary policies.', 'Learn about different types of insurance and how much coverage you actually need.', 'insurance', 'Financial Team', 7),
('Tax Planning Strategies', 'tax-planning-strategies', 'Effective tax planning can save you thousands of rupees annually. Utilize tax-saving investments under Section 80C like ELSS mutual funds, PPF, and life insurance premiums. Keep track of medical expenses and home loan interest for additional deductions. Plan your investments at the beginning of the financial year rather than rushing at the end.', 'Smart strategies to minimize your tax liability while building wealth.', 'taxes', 'Financial Team', 9),
('Planning for Retirement', 'planning-for-retirement', 'Retirement planning should start as early as possible to leverage the power of compounding. Calculate how much you will need for retirement by considering inflation and your desired lifestyle. Contribute to your Employee Provident Fund (EPF) and consider additional retirement savings through PPF, NPS, or retirement mutual funds. The earlier you start, the less you need to save each month.', 'Start planning for retirement early to ensure financial independence in your golden years.', 'retirement', 'Financial Team', 12);